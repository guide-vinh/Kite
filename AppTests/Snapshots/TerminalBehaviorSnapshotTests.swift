import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), step 50 W1 and the Settings split: the whole Settings → Shell pane (the real
/// `ShellSettingsView`: the Behaviour group, then the Kite terminal group) at Small and Extra Large, in English and
/// Vietnamese, light and dark, as `s50-settings-shell-<size>-<locale>-<light|dark>.png`. Copy on select is on and new
/// tabs open in the current tab's folder, so both states of the controls show. Fakes only. (The ⌘V image switch is in
/// Settings → General's AI agents group since step 50 X3c: `s50-notify-*`.)
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalBehaviorSnapshotTests {
    /// The host: the Settings width at the size, tall enough for the whole pane at Extra Large.
    private static let paneHeight: CGFloat = 1100
    nonisolated static let sizes: [UITextSize] = [.small, .extraLarge]
    nonisolated static let languages = ["en", "vi"]

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalBehaviorSnapshotTests.self)
            .pairs(TerminalBehaviorSnapshotTests.sizes, TerminalBehaviorSnapshotTests.languages)
    )
    func shellPane(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let store = FakeSettingsStore()
            store.set(true, for: AppSettings.terminalCopiesOnSelect)
            store.set(TerminalNewTabFolder.currentTabFolder, for: AppSettings.terminalNewTabFolder)
            let settings = TextSizeSnapshotTests.theme(size, store: store)
            let view = ShellSettingsView()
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
            let name = "s50-settings-shell-\(size.rawValue)-\(language)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }
}
