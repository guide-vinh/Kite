import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import TerminalKit
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), brief 49 Peer 5 (FR-TERM-25), English and Vietnamese, light and dark:
/// - `p5-restored-tab-medium-<en|vi>-<light|dark>.png`: the terminal-first project window with a restored tab: the
///   saved output, the dim "Restored <date, time>" line, and the new prompt below it. The bytes are the ones the
///   sessions feed (`TerminalRestoredScrollback`), written into real (never started) Kite terminal views;
/// - `p5-output-settings-<small|extraLarge>-<en|vi>-<light|dark>.png`: Settings → General's whole pane with Restore
///   terminal output under Restore terminal tabs; `p5-output-settings-off-…`: the same with Restore terminal tabs off
///   (the output row disabled).
/// Fakes only (in-memory settings, no shell is started).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalScrollbackRestoreSnapshotTests {
    private static let paneHeight: CGFloat = 900
    nonisolated static let sizes: [UITextSize] = [.small, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    /// When the output was saved: 11 Nov 2026, 09:41 UTC (the separator shows it).
    private static let savedAt = Date(timeIntervalSince1970: 1_794_390_060)
    private static let saved = [
        "user@mac ~/Developer/lumen-notes % swift test",
        "Building for debugging...",
        "[12/12] Linking lumen-notesPackageTests",
        "Test Suite 'All tests' passed.",
        "     Executed 48 tests, with 0 failures (0 unexpected) in 1.204 seconds",
        "user@mac ~/Developer/lumen-notes % git status --short",
        " M Sources/NoteIndex.swift",
        "?? Notes/Tiếng Việt.md",
    ].joined(separator: "\n")
    private static let prompt = "user@mac ~/Developer/lumen-notes % "

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalScrollbackRestoreSnapshotTests.self)
            .languages(TerminalScrollbackRestoreSnapshotTests.languages)
    )
    func restoredTab(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let bundle = try #require(TerminalRestoreStrings.bundle(forLanguage: language))
        let bytes = TerminalRestoredScrollback.bytes(
            for: TerminalSavedScrollback(text: Self.saved, savedAt: Self.savedAt),
            locale: Locale(identifier: language), bundle: bundle
        )
        let sample = String(decoding: bytes, as: UTF8.self) + Self.prompt
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let opened = await TerminalFirstWindow.open(
                size: .medium, language: language, appearance: appearance, width: .minimum
            )
            try await opened.render(
                name: "p5-restored-tab-medium-\(language)", appearance: appearanceName, in: directory, sample: sample
            )
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalScrollbackRestoreSnapshotTests.self)
            .pairs(TerminalScrollbackRestoreSnapshotTests.sizes, TerminalScrollbackRestoreSnapshotTests.languages)
    )
    func settingsPane(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for restoresTabs in [true, false] {
            for (appearanceName, appearance) in matrix.appearances() {
                let store = FakeSettingsStore()
                store.set(restoresTabs, for: AppSettings.restoresTerminalTabs)
                let name = restoresTabs ? "p5-output-settings" : "p5-output-settings-off"
                try await renderPane(
                    store: store, size: size, language: language, appearance: appearance,
                    name: "\(name)-\(size.rawValue)-\(language)", appearanceName: appearanceName, in: directory
                )
            }
        }
    }

    private func renderPane(
        store: FakeSettingsStore, size: UITextSize, language: String, appearance: NSAppearance.Name,
        name: String, appearanceName: String, in directory: URL
    ) async throws {
        let factor = size.scale.factor
        let view = GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: store))
            .padding(Layout.panelGutter)
            .background { ShellGlassBackground() }
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
        let window = SnapshotRenderer.window(
            with: view, appearance: appearance,
            size: NSSize(
                width: (Layout.settingsWindowWidth.base * factor).rounded(),
                height: (Self.paneHeight * factor).rounded()
            )
        )
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
        window.close()
    }
}
