import AppKit
@testable import Kite
import SwiftUI
import Testing

/// RV1-P1: the layout audit on hosted windows, in light and dark: synthetic SwiftUI and AppKit layouts with one
/// planted defect each (and the same layout without it), then a real Kite screen (Settings, Appearance, English,
/// Medium), whose findings are attached to the test result but not yet asserted.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct LayoutAuditHostedTests {
    nonisolated static let appearances = ["light", "dark"]
    static let windowSize = NSSize(width: 400, height: 240)
    static let vietnamese = "Sửa commit cuối cùng của nhánh"
    /// A width far below the Vietnamese label's (about 190 pt in the body font).
    static let narrowWidth = 80.0
    /// Far enough to the right to leave the window from its middle.
    static let outsideOffset = 320.0
    /// How far the second of two overlapping buttons sits from the first.
    static let overlapOffset = 15.0
    static let buttonSpacing = 12.0
    /// The opacity that makes secondary text unreadable (brief RV1-P1).
    static let faintOpacity = 0.25

    static func appearance(_ name: String) -> NSAppearance.Name {
        name == "dark" ? .darkAqua : .aqua
    }

    /// The audit of `content` hosted in a key-looking window in `appearance`, after it settled and was captured.
    private func audit(_ content: some View, _ appearance: String) async throws -> LayoutAudit.Result {
        let window = SnapshotRenderer.window(
            with: content.frame(maxWidth: .infinity, maxHeight: .infinity),
            appearance: Self.appearance(appearance),
            size: Self.windowSize
        )
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return LayoutAudit.audit(window, bitmap: bitmap)
    }

    private func kinds(_ result: LayoutAudit.Result, label: String) -> [LayoutFinding.Kind] {
        result.findings.filter { $0.label == label }.map(\.kind)
    }

    // MARK: SwiftUI

    @Test(arguments: appearances)
    func clippedVietnameseLabelIsTruncated(_ appearance: String) async throws {
        let result = try await audit(Text(Self.vietnamese).lineLimit(1).frame(width: Self.narrowWidth), appearance)
        #expect(kinds(result, label: Self.vietnamese) == [.truncated], "\(result.findings)")
    }

    @Test(arguments: appearances)
    func vietnameseLabelWithRoomHasNoFinding(_ appearance: String) async throws {
        let result = try await audit(Text(Self.vietnamese).lineLimit(1), appearance)
        #expect(result.elements.contains { $0.label == Self.vietnamese && $0.source == .swiftUI })
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    @Test(arguments: appearances)
    func buttonsOffsetOntoEachOtherOverlap(_ appearance: String) async throws {
        let content = ZStack(alignment: .topLeading) {
            Button("Một") {}
            Button("Hai") {}.offset(x: Self.overlapOffset)
        }
        let result = try await audit(content, appearance)
        #expect(result.findings.map(\.kind) == [.overlap], "\(result.findings)")
    }

    @Test(arguments: appearances)
    func spacedButtonsHaveNoFinding(_ appearance: String) async throws {
        let content = HStack(spacing: Self.buttonSpacing) {
            Button("Một") {}
            Button("Hai") {}
            Button("Ba") {}
        }
        let result = try await audit(content, appearance)
        #expect(result.elements.filter { $0.role == NSAccessibility.Role.button.rawValue }.count == 3)
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    @Test(arguments: appearances)
    func labelOffsetOutsideTheWindowIsOutside(_ appearance: String) async throws {
        let result = try await audit(Text("Ngoài khung").offset(x: Self.outsideOffset), appearance)
        #expect(kinds(result, label: "Ngoài khung").contains(.outside), "\(result.findings)")
    }

    @Test(arguments: appearances)
    func faintSecondaryTextHasLowContrast(_ appearance: String) async throws {
        let content = Text(Self.vietnamese).foregroundStyle(.secondary).opacity(Self.faintOpacity)
        let result = try await audit(content, appearance)
        #expect(kinds(result, label: Self.vietnamese) == [.contrast], "\(result.findings)")
    }

    @Test(arguments: appearances)
    func primaryTextHasEnoughContrast(_ appearance: String) async throws {
        let result = try await audit(Text(Self.vietnamese).foregroundStyle(.primary), appearance)
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    // MARK: AppKit

    @Test(arguments: appearances)
    func appKitLabelNarrowerThanItsTextIsTruncated(_ appearance: String) async throws {
        let narrow = NSTextField(labelWithString: Self.vietnamese)
        narrow.frame = NSRect(x: 20, y: 40, width: Self.narrowWidth, height: narrow.intrinsicContentSize.height)
        let roomy = NSTextField(labelWithString: Self.vietnamese)
        roomy.sizeToFit()
        roomy.setFrameOrigin(NSPoint(x: 20, y: 120))
        let result = try await auditAppKit([narrow, roomy], appearance)
        #expect(result.findings.map(\.kind) == [.truncated], "\(result.findings)")
        #expect(result.findings.first?.limit == Self.narrowWidth)
    }

    @Test(arguments: appearances)
    func appKitButtonsOverlapOnlyWhenOffsetOntoEachOther(_ appearance: String) async throws {
        let buttons = ["Một", "Hai", "Ba"].map { NSButton(title: $0, target: nil, action: nil) }
        buttons.forEach { $0.sizeToFit() }
        let width = buttons[0].frame.width
        buttons[0].setFrameOrigin(NSPoint(x: 20, y: 40))
        buttons[1].setFrameOrigin(NSPoint(x: 20 + Self.overlapOffset, y: 40))
        buttons[2].setFrameOrigin(NSPoint(x: 20 + Self.overlapOffset + width + Self.buttonSpacing * 4, y: 40))
        let result = try await auditAppKit(buttons, appearance)
        let seen = result.elements.map { "\($0.role) \($0.label) \($0.frame) parent \($0.parentID ?? -1)" }
        #expect(result.findings.map(\.kind) == [.overlap], "\(result.findings) in \(seen)")
        #expect(result.findings.first?.label == "Một")
    }

    // MARK: A real Kite screen

    /// The Settings window on Appearance (English, Medium, light) audits within `LayoutAuditLimits.maximumAuditTime`
    /// and sees its SwiftUI elements. Its findings are attached (`settings-appearance-layout.txt`), not asserted yet:
    /// the triage of current findings is a later step (RV1 P3/P4).
    @Test(.tags(.timingBudget), .runsTimingBudget) func settingsAppearanceAudits() async throws {
        let window = Self.settingsWindow()
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        let clock = ContinuousClock()
        let start = clock.now
        let result = LayoutAudit.audit(window, bitmap: bitmap)
        let elapsed = clock.now - start
        #expect(elapsed < LayoutAuditLimits.maximumAuditTime)
        #expect(!result.reachedLimit)
        #expect(result.elements.contains { $0.source == .swiftUI && $0.label == "Theme" })
        let lines = ["audit \(elapsed), \(result.elements.count) elements, \(result.findings.count) findings"]
            + result.findings.map(\.description)
        Attachment.record(lines.joined(separator: "\n"), named: "settings-appearance-layout.txt")
    }

    /// The real Settings window content on Appearance, English, Medium (as `SettingsAppearanceFitTests` hosts it).
    private static func settingsWindow() -> NSWindow {
        let store = FakeSettingsStore()
        let settings = TextSizeSnapshotTests.theme(.medium, store: store)
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
            keymap: KeymapSettingsViewModel(store: store),
            navigation: SettingsNavigationViewModel(selectedTab: .appearance)
        )
        .appTheme(settings)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(TerminalBehaviorSettingsViewModel(store: store))
        .environment(TerminalNotificationSettingsViewModel(
            store: store, poster: FakeLocalNotificationPoster(status: .notDetermined), opener: FakeExternalURLOpener()
        ))
        .environment(\.locale, Locale(identifier: "en"))
        let scale = UITextSize.medium.scale
        let size = NSSize(
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
        )
        return SnapshotRenderer.window(with: view, appearance: .aqua, size: size)
    }

    private func auditAppKit(_ views: [NSView], _ appearance: String) async throws -> LayoutAudit.Result {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.windowSize), styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.appearance = NSAppearance(named: Self.appearance(appearance))
        let content = NSView(frame: NSRect(origin: .zero, size: Self.windowSize))
        views.forEach(content.addSubview)
        window.contentView = content
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return LayoutAudit.audit(window, bitmap: bitmap)
    }
}
