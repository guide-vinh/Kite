import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`): the Settings window's Appearance and Terminal tabs in light and dark, and the
/// Appearance tab in Vietnamese. The real `SettingsView` in a hosted window sized to its content, like the Settings
/// scene sizes it; fakes only (in-memory settings, a fixed font list).
@MainActor
struct SettingsSnapshotTests {
    /// The starting window size; the window is then fitted to the tab's content.
    private static let startSize = NSSize(width: Layout.settingsContentWidth, height: 400)

    private func render(
        _ name: String,
        tab: SettingsTab,
        locale: Locale = Locale(identifier: "en"),
        appearances: [(name: String, appearance: NSAppearance.Name)] = SnapshotRenderer.appearances,
        in directory: URL
    ) async throws {
        for (appearanceName, appearance) in appearances {
            let store = FakeSettingsStore()
            let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
            let view = SettingsView(
                general: GeneralSettingsViewModel(store: store),
                terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                keymap: KeymapSettingsViewModel(store: store),
                navigation: SettingsNavigationViewModel(selectedTab: tab)
            )
            .appTheme(settings)
            .environment(\.locale, locale)
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.startSize)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            if let fitting = window.contentView?.fittingSize, fitting.width > 0, fitting.height > 0 {
                window.setContentSize(fitting)
            }
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func appearanceTab() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render("settings", tab: .appearance, in: directory)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminalTab() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render("settings-terminal", tab: .terminal, in: directory)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func appearanceTabInVietnamese() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render(
            "settings-appearance-vi",
            tab: .appearance,
            locale: Locale(identifier: "vi"),
            appearances: [("light", .aqua)],
            in: directory
        )
    }

    /// Step 25 round A1: Settings → Keymap with the default JetBrains (macOS) preset, English, light and dark.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func keymapTab() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render("k-keymap", tab: .keymap, in: directory)
    }

    /// Not one of the requested renders: the General tab, in Vietnamese (its note is the longest string).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func generalTabInVietnamese() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render(
            "settings-general-vi",
            tab: .general,
            locale: Locale(identifier: "vi"),
            appearances: [("light", .aqua)],
            in: directory
        )
    }
}
