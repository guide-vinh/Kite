import AppKit
import SwiftUI
import Testing

/// RV1-P4: the census's false-alarm patterns reproduced in hosted windows (light and dark), next to the defect each
/// check must still find: a lazy list scrolled in a short window, a SwiftUI-hosted `NSTextField`, a callout label, a
/// close button inside its pill, and a faint label under a scrim, under an empty view and under nothing.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct LayoutFalseAlarmHostedTests {
    nonisolated static let appearances = LayoutAuditHostedTests.appearances
    static let rowCount = 40
    static let rowHeight = 40.0
    static let pillSize = CGSize(width: 80, height: 24)
    static let closeSize = 12.0
    static let closeInset = 6.0
    static let fieldWidth = 200.0
    static let narrowWidth = 60.0
    static let callout = "Matches: 11 · Files: 4"
    /// A label colour close to the window's background: light grey on light, dark grey on dark.
    static let faintWhite = ["light": 0.82, "dark": 0.3]
    static let scrimOpacity = 0.6
    static let labelOrigin = CGPoint(x: 20, y: 120)

    /// The audit of `content` hosted in `appearance`, and every element the walk saw (on screen or not).
    private func audit(
        _ content: some View, _ appearance: String
    ) async throws -> (result: LayoutAudit.Result, all: [LayoutElement]) {
        let window = SnapshotRenderer.window(
            with: content.frame(maxWidth: .infinity, maxHeight: .infinity),
            appearance: LayoutAuditHostedTests.appearance(appearance),
            size: LayoutAuditHostedTests.windowSize
        )
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return (LayoutAudit.audit(window, bitmap: bitmap), LayoutElementCollector.collect(in: window).elements)
    }

    /// Pattern 2: rows the lazy stack has not placed (all at one place below its content) are off screen.
    @Test(arguments: appearances)
    func lazyRowsOffScreenAreNotJudged(_ appearance: String) async throws {
        let list = ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0 ..< Self.rowCount, id: \.self) { index in
                    Button("Row \(index)") {}
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
                }
            }
        }
        let (result, all) = try await audit(list, appearance)
        let rows = all.filter { $0.label.hasPrefix("Row ") }
        #expect(rows.contains { $0.label == "Row 0" && $0.visibleRect != nil })
        #expect(LayoutChecks.onScreen(rows).count < rows.count, "no row off screen: \(rows.map(\.frame))")
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    /// Pattern 3: an `NSTextField` in SwiftUI reaches its alignment insets (2 pt) past its slot.
    @Test(arguments: appearances)
    func hostedTextFieldWithinItsInsetsIsNotOutside(_ appearance: String) async throws {
        let result = try await audit(PlainField().frame(width: Self.fieldWidth).fixedSize(), appearance).result
        let field = try #require(result.elements.first { $0.role == NSAccessibility.Role.textField.rawValue })
        let parent = try #require(result.elements.first { $0.id == field.parentID })
        #expect(LayoutChecks.distance(of: field.frame, outside: parent.frame) > LayoutAuditLimits.outsideTolerance)
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    /// Pattern 4: a callout label (taller line than a 12 pt system font) that fits, and one that does not.
    @Test(arguments: appearances)
    func calloutLabelIsJudgedInItsOwnFont(_ appearance: String) async throws {
        let content = VStack {
            Text(Self.callout).font(.callout).lineLimit(1)
            Text(Self.callout).font(.callout).lineLimit(1).frame(width: Self.narrowWidth)
        }
        let result = try await audit(content, appearance).result
        #expect(result.findings.map(\.kind) == [.truncated], "\(result.findings)")
    }

    /// Pattern 1: a close button inside its pill (siblings in the accessibility tree).
    @Test(arguments: appearances)
    func closeButtonInsideItsPillIsNotAnOverlap(_ appearance: String) async throws {
        let pill = ZStack(alignment: .trailing) {
            Button {} label: {
                Text("Running, zsh").frame(width: Self.pillSize.width, height: Self.pillSize.height)
            }
            .buttonStyle(.plain)
            Button {} label: {
                Image(systemName: "xmark").frame(width: Self.closeSize, height: Self.closeSize)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Tab")
            .padding(.trailing, Self.closeInset)
        }
        let result = try await audit(pill, appearance).result
        #expect(result.elements.filter { $0.role == NSAccessibility.Role.button.rawValue }.count >= 2)
        #expect(result.findings.isEmpty, "\(result.findings)")
    }

    /// Pattern 5: a faint label is found when nothing covers it and under a view that draws nothing; under a scrim
    /// drawn above it, it is covered and not judged.
    @Test(arguments: appearances)
    func faintLabelUnderAScrimIsCoveredButNotUnderAnEmptyView(_ appearance: String) async throws {
        let bare = try await auditFaintLabel(cover: nil, appearance)
        let empty = try await auditFaintLabel(cover: .clear, appearance)
        let scrim = try await auditFaintLabel(cover: NSColor.black.withAlphaComponent(Self.scrimOpacity), appearance)
        #expect(bare.map(\.kind) == [.contrast], "\(bare)")
        #expect(empty.map(\.kind) == [.contrast], "\(empty)")
        #expect(scrim.isEmpty, "\(scrim)")
    }

    private func auditFaintLabel(cover: NSColor?, _ appearance: String) async throws -> [LayoutFinding] {
        let label = NSTextField(labelWithString: LayoutAuditHostedTests.vietnamese)
        label.textColor = NSColor(white: Self.faintWhite[appearance] ?? 0, alpha: 1)
        label.sizeToFit()
        label.setFrameOrigin(Self.labelOrigin)
        var views: [NSView] = [label]
        if let cover {
            let fill = FillView(frame: NSRect(origin: .zero, size: LayoutAuditHostedTests.windowSize))
            fill.color = cover
            views.append(fill)
        }
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: LayoutAuditHostedTests.windowSize),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.appearance = NSAppearance(named: LayoutAuditHostedTests.appearance(appearance))
        let content = NSView(frame: NSRect(origin: .zero, size: LayoutAuditHostedTests.windowSize))
        views.forEach(content.addSubview)
        window.contentView = content
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return LayoutAudit.audit(window, bitmap: bitmap).findings
    }
}

/// A view that fills its bounds with `color` (a scrim when translucent, nothing when clear).
private final class FillView: NSView {
    var color = NSColor.clear

    override func draw(_: NSRect) {
        color.setFill()
        bounds.fill(using: .sourceOver)
    }
}

/// An `NSTextField` hosted in SwiftUI, as Kite's popup fields are.
private struct PlainField: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSTextField {
        let field = NSTextField(string: "")
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.placeholderString = "Filter"
        return field
    }

    func updateNSView(_: NSTextField, context _: Context) {}
}
