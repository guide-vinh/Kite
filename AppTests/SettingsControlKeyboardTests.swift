import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Piece E4: the Floating Glass Settings switch and segmented control take keyboard focus and work from the keyboard.
/// Search Everywhere's Settings navigation (`.settingsControl`) focuses the real control in the real pane; Space then
/// flips the switch and the arrow keys move the segmented selection. The keys are real key-down events through the
/// hosting window (`RealKeyEvent`, never posted). The 2 pt accent ring is drawn only with the focus.
@MainActor
struct SettingsControlKeyboardTests {
    private static let size = NSSize(width: Layout.settingsWindowWidth, height: 520)

    private func host(_ view: some View) -> NSWindow {
        let window = HostingWindowFactory.makeWindow(
            with: view.environment(\.palette, Palette(theme: .kiteSky)), size: Self.size, appearance: .aqua,
            appearsKey: true
        )
        window.makeKeyAndOrderFront(nil)
        return window
    }

    /// Time for SwiftUI to apply one key's change before the next key (two keys sent in one run-loop turn reach the
    /// control before it has re-rendered with the first change).
    private static let keyGap: Duration = .milliseconds(200)

    private func press(_ key: KeyEquivalent, in window: NSWindow) async throws {
        try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key.character, modifiers: [])))
        try await Task.sleep(for: Self.keyGap)
    }

    @Test func navigationFocusesTheSwitchAndSpaceFlipsIt() async throws {
        let store = FakeSettingsStore()
        let general = GeneralSettingsViewModel(store: store)
        let navigation = SettingsNavigationViewModel(selectedTab: .general)
        navigation.show(.showHiddenFiles)
        let window = host(GeneralSettingsView(viewModel: general).environment(navigation))
        defer { window.close() }
        #expect(await Poll.until { navigation.pendingFocus == nil }, "the switch took the focus request")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        let before = general.showHiddenFiles
        try await press(.space, in: window)
        #expect(await Poll.until { general.showHiddenFiles != before }, "Space flips the focused switch")
        try await press(.space, in: window)
        #expect(await Poll.until { general.showHiddenFiles == before }, "and flips it back")
        #expect(general.respectGitignore == GeneralSettingsViewModel(store: FakeSettingsStore()).respectGitignore)
    }

    @Test func navigationFocusesTheSegmentedControlAndArrowsMoveIt() async throws {
        let store = FakeSettingsStore()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        appearance.appearance = .system
        let navigation = SettingsNavigationViewModel(selectedTab: .appearance)
        navigation.show(.appearanceMode)
        let window = host(AppearanceSettingsView(appearance: appearance).environment(navigation))
        defer { window.close() }
        #expect(await Poll.until { navigation.pendingFocus == nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await press(.rightArrow, in: window)
        #expect(await Poll.until { appearance.appearance == .light })
        try await press(.downArrow, in: window)
        #expect(await Poll.until { appearance.appearance == .dark })
        try await press(.rightArrow, in: window)
        try await press(.leftArrow, in: window)
        #expect(await Poll.until { appearance.appearance == .light }, "stops at the end, then moves back")
        #expect(appearance.sidebarTextSize == AppearanceSettingsViewModel(
            store: FakeSettingsStore(), appearanceApplier: FakeAppearanceApplier()
        ).sidebarTextSize, "the other segmented control did not move")
    }

    /// The ring: drawn in `AccentColor` around the focused switch, gone without the focus. The pixels that change when
    /// the switch takes the focus are the ring's, close to the accent colour; losing the focus restores the render.
    @Test func focusRingFollowsTheFocus() async throws {
        #expect(SettingsControlStyle.focusRing == .accentColor)
        #expect(Layout.settingsFocusRingWidth == 2)
        let focus = FocusBox()
        let window = host(FocusHarness(focus: focus))
        defer { window.close() }
        let accent = try UIContrastBackdrops.asset(.accentColor, ContrastScope(theme: .kiteSky, appearance: .aqua))
        // A capture right after a focus change can still show the previous frame: each one is taken after a first
        // capture and a second settle.
        func capture() async throws -> [RGBA] {
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            _ = PixelProbe.pixels(in: window)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            return PixelProbe.pixels(in: window)
        }
        focus.isFocused = false
        let unfocused = try await capture()
        focus.isFocused = true
        let focused = try await capture()
        focus.isFocused = false
        let unfocusedAgain = try await capture()
        let changed = zip(unfocused, focused).filter { !PixelProbe.matches($1, $0) }.map(\.1)
        let closest = changed.map { Self.distance($0, accent) }.min() ?? .infinity
        #expect(!changed.isEmpty, "the focus changed nothing")
        #expect(closest <= Self.accentDistance, "closest changed pixel is \(closest) from \(accent)")
        #expect(zip(unfocused, unfocusedAgain).allSatisfy { PixelProbe.matches($1, $0) }, "the ring stayed")
    }

    /// The largest channel difference between the ring's most saturated pixel and the accent: the 2 pt ring at 2× is
    /// anti-aliased on both edges, so its core is lighter than the token (measured #478AD5 for #1877D2, 0.18).
    private static let accentDistance = 0.2

    private static func distance(_ lhs: RGBA, _ rhs: RGBA) -> Double {
        max(abs(lhs.red - rhs.red), abs(lhs.green - rhs.green), abs(lhs.blue - rhs.blue))
    }
}

/// The focus the ring test asks for.
@MainActor
@Observable
private final class FocusBox {
    var isFocused = false
}

/// One off switch whose keyboard focus follows `FocusBox`. Without it the focus is on a second, empty focusable view
/// (otherwise the window's default focus would land on the switch).
private struct FocusHarness: View {
    private enum Target: Hashable {
        case other, toggle
    }

    let focus: FocusBox
    @State private var isOn = false
    @FocusState private var target: Target?

    var body: some View {
        VStack(spacing: Layout.spacingXLarge) {
            Color.clear
                .frame(width: Layout.switchWidth, height: Layout.switchHeight)
                .focusable()
                .focusEffectDisabled()
                .focused($target, equals: .other)
            SettingsSwitch(isOn: $isOn, title: Text(verbatim: "Switch"))
                .focused($target, equals: .toggle)
        }
        .padding(Layout.spacingXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette(theme: .kiteSky).cardBackground)
        .onChange(of: focus.isFocused, initial: true) { _, wanted in
            target = wanted ? .toggle : .other
        }
    }
}
