import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// Settings > Appearance > Text size (step 28): the shared settings model loads and stores `uiTextSize` through the
/// typed store, an unknown stored value falls back to Medium, the theme modifier puts its scale in the environment, and
/// the row's segmented control takes keyboard focus from Search Everywhere's navigation and moves with the arrows.
@MainActor
struct UITextSizeSettingsTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "UITextSizeSettingsTests")
    private static let windowSize = NSSize(width: Layout.settingsWindowWidth.base, height: 520)
    /// Time for SwiftUI to apply one key's change before the next key.
    private static let keyGap: Duration = .milliseconds(200)

    private func makeModel(_ store: some SettingsStore = FakeSettingsStore()) -> AppearanceSettingsViewModel {
        AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
    }

    @Test func keyAndDefault() {
        #expect(AppSettings.uiTextSize.name == "appearance.textSize")
        #expect(AppSettings.uiTextSize.defaultValue == .medium)
        #expect(makeModel().uiTextSize == .medium)
        #expect(UITextSize.allCases.map(\.rawValue) == ["small", "medium", "large", "extraLarge"])
    }

    /// Every size written through a real `UserDefaults` store comes back in a new model (next launch).
    @Test(arguments: UITextSize.allCases)
    func roundTripsThroughUserDefaults(_ size: UITextSize) throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let model = makeModel(store)
        model.uiTextSize = size
        #expect(store.value(for: AppSettings.uiTextSize) == size)
        #expect(makeModel(store).uiTextSize == size)
        #expect(makeModel(store).sidebarTextSize == .medium, "the sidebar size is a separate setting")
    }

    @Test func unknownStoredValueDecodesToMedium() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        suite.defaults.set(Data("\"huge\"".utf8), forKey: AppSettings.uiTextSize.name)
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        #expect(store.value(for: AppSettings.uiTextSize) == .medium)
        #expect(makeModel(store).uiTextSize == .medium)
    }

    /// The theme modifier publishes the chosen size's scale, and the sidebar set composed with it.
    @Test func themeModifierPublishesTheScale() async {
        let model = makeModel()
        model.uiTextSize = .extraLarge
        model.sidebarTextSize = .large
        let probe = EnvironmentProbe()
        let window = HostingWindowFactory.makeWindow(
            with: EnvironmentProbeView(probe: probe).appTheme(model), size: NSSize(width: 100, height: 100)
        )
        defer { window.close() }
        #expect(await Poll.until { probe.scale == UITextSize.extraLarge.scale })
        #expect(probe.typography == SidebarTypography.tokens(for: .large, scale: UITextSize.extraLarge.scale))
        model.uiTextSize = .small
        #expect(await Poll.until { probe.scale == UITextSize.small.scale }, "a change re-renders in place")
    }

    @Test func navigationFocusesTheTextSizeControlAndArrowsMoveIt() async throws {
        let appearance = makeModel()
        let navigation = SettingsNavigationViewModel(selectedTab: .appearance)
        navigation.show(.uiTextSize)
        let window = HostingWindowFactory.makeWindow(
            with: AppearanceSettingsView(appearance: appearance).environment(navigation)
                .environment(\.palette, Palette(theme: .kiteSky)),
            size: Self.windowSize, appearance: .aqua, appearsKey: true
        )
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        #expect(SettingsControl.uiTextSize.tab == .appearance)
        #expect(await Poll.until { navigation.pendingFocus == nil }, "the control took the focus request")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        try await press(.rightArrow, in: window)
        #expect(await Poll.until { appearance.uiTextSize == .large })
        try await press(.downArrow, in: window)
        #expect(await Poll.until { appearance.uiTextSize == .extraLarge })
        try await press(.rightArrow, in: window)
        try await press(.leftArrow, in: window)
        #expect(await Poll.until { appearance.uiTextSize == .large }, "stops at the end, then moves back")
        try await press(.upArrow, in: window)
        try await press(.leftArrow, in: window)
        #expect(await Poll.until { appearance.uiTextSize == .small })
        #expect(appearance.sidebarTextSize == .medium, "the other segmented controls did not move")
        #expect(appearance.appearance == makeModel().appearance)
    }

    private func press(_ key: KeyEquivalent, in window: NSWindow) async throws {
        try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key.character, modifiers: [])))
        try await Task.sleep(for: Self.keyGap)
    }
}

/// What `EnvironmentProbeView` last read from its environment.
@MainActor
private final class EnvironmentProbe {
    var scale: UIScale?
    var typography: SidebarTypography?
}

private struct EnvironmentProbeView: View {
    let probe: EnvironmentProbe
    @Environment(\.uiScale) private var scale
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        probe.scale = scale
        probe.typography = typography
        return Color.clear
    }
}
