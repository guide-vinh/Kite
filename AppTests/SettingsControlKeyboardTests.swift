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
    private static let size = NSSize(width: Layout.settingsWindowWidth.base, height: 520)

    private func host(_ view: some View) -> NSWindow {
        let window = HostingWindowFactory.makeWindow(
            with: view.environment(\.palette, Palette(theme: .kiteSky)), size: Self.size, appearance: .aqua,
            appearsKey: true
        )
        // A fixed backing colour space: by default the window takes its screen's (the display's ICC profile), and the
        // pixels read back in sRGB then depend on which display the test runs on (#1877D2 read #4F8AD7 on one display,
        // #178CDB on another and in sRGB; CLAUDE.md §8: no test depends on the machine).
        window.colorSpace = .sRGB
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

    /// ST2: the Settings window's default focus is the tab bar (its first focusable view), so no control has the focus
    /// (and its ring) when the window opens: Space flips nothing, and the arrow keys move the tab selection. Search
    /// Everywhere's navigation still moves the focus to a control (Space then flips it). Tab traversal into the pane
    /// follows the system's Keyboard navigation setting, which a test must not depend on (CLAUDE.md §8).
    @Test func tabBarHasTheDefaultFocus() async throws {
        let store = FakeSettingsStore()
        let general = GeneralSettingsViewModel(store: store)
        let navigation = SettingsNavigationViewModel(selectedTab: .general)
        let window = host(Self.settingsView(store: store, general: general, navigation: navigation))
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let before = general.showHiddenFiles
        try await press(.space, in: window)
        #expect(general.showHiddenFiles == before, "Space at open flips no switch")
        try await press(.rightArrow, in: window)
        #expect(await Poll.until { navigation.selectedTab == .editor }, "→ on the tab bar selects the next tab")
        try await press(.leftArrow, in: window)
        #expect(await Poll.until { navigation.selectedTab == .general }, "← selects the previous tab")
        navigation.show(.showHiddenFiles)
        #expect(await Poll.until { navigation.pendingFocus == nil }, "the switch took the focus request")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        try await press(.space, in: window)
        #expect(await Poll.until { general.showHiddenFiles != before }, "the navigated switch has the focus")
    }

    /// The ring: drawn in `AccentColor` around the focused switch, gone without the focus. The pixels that change when
    /// the switch takes the focus are the ring's, close to the accent colour; losing the focus restores the render.
    @Test(.tags(.rendering), .runsRendering) func focusRingFollowsTheFocus() async throws {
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

    /// Fix round 1 (F2): the switch's ring is a whole capsule outside the track, as the Settings window draws it when
    /// Search Everywhere focuses the switch. Two identical windows, one focusing the second switch and one the first:
    /// the pixels that are (at least half) accent only in the second are the first switch's ring. They span the track
    /// plus the gap and the ring on every side, and every one lies inside the capsule they span: the round-3 ring,
    /// stroked as SwiftUI's capsule primitive, came out of the capture with flat bars at its ends, outside that capsule
    /// (`SettingsFocusRingShape`).
    @Test(.tags(.rendering), .runsRendering) func switchRingIsAWholeCapsuleOutsideTheTrack() async throws {
        let accent = try UIContrastBackdrops.asset(.accentColor, ContrastScope(theme: .kiteSky, appearance: .aqua))
        let before = try await Self.settingsCapture(focusing: .respectGitignore)
        let after = try await Self.settingsCapture(focusing: .showHiddenFiles)
        let ring = zip(before.pixels, after.pixels).enumerated().filter { _, pair in
            !PixelProbe.matches(pair.1, pair.0) && Self.distance(pair.1, accent) <= Self.halfCoverageDistance
        }.map { CGPoint(x: $0.offset % after.columns, y: $0.offset / after.columns) }
        let minX = try #require(ring.map(\.x).min()), maxX = try #require(ring.map(\.x).max())
        let minY = try #require(ring.map(\.y).min()), maxY = try #require(ring.map(\.y).max())
        let bounds = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        let outset = 2 * (Layout.settingsFocusRingGap + Layout.settingsFocusRingWidth)
        let expected = CGSize(
            width: (Layout.switchWidth.base + outset) * after.scale,
            height: (Layout.switchHeight.base + outset) * after.scale
        )
        #expect(abs(bounds.height - expected.height) <= Self.ringSizeTolerance, "ring \(bounds.height) px high")
        #expect(abs(bounds.width - expected.width) <= Self.ringSizeTolerance, "ring \(bounds.width) px wide")
        let outside = ring.filter { Self.capsuleDistance(of: $0, in: bounds) > bounds.height / 2 + Self.edgeTolerance }
        #expect(outside.isEmpty, "\(outside.count) ring pixels outside the capsule, e.g. \(outside.prefix(3))")
    }

    /// The distance from the centre of pixel `point` to the nearest point of the centre line of the capsule that fills
    /// `bounds` (a horizontal segment): within half the height, the pixel is inside the capsule.
    private static func capsuleDistance(of point: CGPoint, in bounds: CGRect) -> CGFloat {
        let radius = bounds.height / 2
        let center = CGPoint(x: point.x + 0.5, y: point.y + 0.5)
        let nearestX = min(max(center.x, bounds.minX + radius), bounds.maxX - radius)
        return hypot(center.x - nearestX, center.y - bounds.midY)
    }

    /// The Settings window's content as the app builds it (tab bar, panes, app theme) on `store`.
    private static func settingsView(
        store: FakeSettingsStore,
        general: GeneralSettingsViewModel,
        navigation: SettingsNavigationViewModel
    ) -> some View {
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        return SettingsView(
            general: general,
            terminal: TerminalSettingsViewModel(appearance: appearance, fontLister: FakeMonospacedFontLister()),
            keymap: KeymapSettingsViewModel(store: store),
            navigation: navigation
        )
        .appTheme(appearance)
        .environment(TerminalEngineSettingsViewModel(store: store))
    }

    /// A Settings window (as the app builds it: tab bar, General pane, app theme) captured as the snapshots are
    /// (`SnapshotRenderer.capture`, the whole frame) once Search Everywhere's navigation has focused `control`.
    private static func settingsCapture(focusing control: SettingsControl) async throws -> SettingsCapture {
        let store = FakeSettingsStore()
        let navigation = SettingsNavigationViewModel(selectedTab: .general)
        let view = settingsView(store: store, general: GeneralSettingsViewModel(store: store), navigation: navigation)
        let size = NSSize(
            width: Layout.settingsWindowWidth.base,
            height: Layout.settingsContentHeight.base
        )
        let window = SnapshotRenderer.window(with: view, appearance: .aqua, size: size)
        defer { window.close() }
        navigation.show(control)
        #expect(await Poll.until { navigation.pendingFocus == nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        let bitmap = try #require(try await SnapshotRenderer.capture(window))
        let frameWidth = try #require(window.contentView?.superview?.bounds.width)
        return SettingsCapture(bitmap: bitmap, scale: CGFloat(bitmap.pixelsWide) / frameWidth)
    }

    /// A ring pixel at least half covered: its largest channel difference from the accent is at most half the
    /// difference between the accent and the light group box behind it.
    private static let halfCoverageDistance = 0.45
    /// Pixels a ring's measured outer size may differ from the drawn shape's: anti-aliasing on each edge.
    private static let ringSizeTolerance: CGFloat = 2
    /// Pixels a half-covered ring pixel's centre may lie past the capsule's edge (its anti-aliased outer row).
    private static let edgeTolerance: CGFloat = 1

    /// The largest channel difference between the ring's most saturated pixel and the accent. The ring's core is solid
    /// and reads back as a solid accent fill does: in the sRGB window #178CDB for #1877D2 (0.08; 2026-11-19). The
    /// 0.18 and 0.21 measured before came from the display's colour profile (`host`), not from anti-aliasing.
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
        VStack(spacing: Layout.spacingXLarge.base) {
            Color.clear
                .frame(width: Layout.switchWidth.base, height: Layout.switchHeight.base)
                .focusable()
                .focusEffectDisabled()
                .focused($target, equals: .other)
            SettingsSwitch(isOn: $isOn, title: Text(verbatim: "Switch"))
                .focused($target, equals: .toggle)
        }
        .padding(Layout.spacingXLarge.base)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette(theme: .kiteSky).cardBackground)
        .onChange(of: focus.isFocused, initial: true) { _, wanted in
            target = wanted ? .toggle : .other
        }
    }
}
