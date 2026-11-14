import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), step 50 W1: the whole Settings → Terminal pane (the real
/// `TerminalSettingsView` with its engine and Behaviour sections) at Small and Extra Large, in English and Vietnamese,
/// light and dark, as `s50-terminal-behavior-<size>-<locale>-<light|dark>.png`. Copy on select is on and new tabs open
/// in the current tab's folder, so both states of the controls show. Fakes only.
@MainActor
struct TerminalBehaviorSnapshotTests {
    /// The host: the Settings width at the size, tall enough for the whole pane at Extra Large.
    private static let paneHeight: CGFloat = 1500

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.small, .extraLarge], ["en", "vi"])
    func terminalPane(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let store = FakeSettingsStore()
            store.set(true, for: AppSettings.terminalCopiesOnSelect)
            store.set(TerminalNewTabFolder.currentTabFolder, for: AppSettings.terminalNewTabFolder)
            let settings = TextSizeSnapshotTests.theme(size, store: store)
            let view = TerminalSettingsView(
                viewModel: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister())
            )
            .padding(Layout.panelGutter)
            .background { ShellGlassBackground() }
            .appTheme(settings)
            .environment(TerminalEngineSettingsViewModel(store: store))
            .environment(TerminalBehaviorSettingsViewModel(store: store))
            .environment(\.locale, Locale(identifier: language))
            let width = size.scale.length(Layout.settingsWindowWidth)
            let window = SnapshotRenderer.window(
                with: view, appearance: appearance, size: NSSize(width: width, height: Self.paneHeight)
            )
            let name = "s50-terminal-behavior-\(size.rawValue)-\(language)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }
}
