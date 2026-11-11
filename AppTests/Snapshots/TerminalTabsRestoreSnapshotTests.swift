import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), brief 43 B4 (FR-TERM-18), Medium and Extra Large, English and Vietnamese,
/// light and dark:
/// - `p-restore-settings-<size>-<en|vi>-<light|dark>.png`: Settings → General's whole pane, with the Restore terminal
///   tabs switch (and its hint) in the Projects group;
/// - `p-restore-strip-<size>-<en|vi>-<light|dark>.png`: the terminal header of a project reopened with three
///   remembered tabs (two custom names, one automatic title; the third selected), in the key window.
/// Fakes only (in-memory settings, no shell is started).
@MainActor
struct TerminalTabsRestoreSnapshotTests {
    private static let rowGap: CGFloat = 12
    private static let stripWidth: CGFloat = 640
    private static let paneHeight: CGFloat = 900

    private static func names(_ language: String) -> (first: String, third: String, sessionTitle: String) {
        language == "vi" ? ("máy chủ", "nhật ký", "zsh — Gói") : ("server", "logs", "zsh — Sources")
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.medium, .extraLarge], ["en", "vi"])
    func settingsPane(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let factor = size.scale.factor
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let store = FakeSettingsStore()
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
            try await SnapshotRenderer.remeasure(window) // The AI Session field's height (brief N1c).
            try await SnapshotRenderer.render(
                window, name: "p-restore-settings-\(size.rawValue)-\(language)", appearance: appearanceName,
                in: directory
            )
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.medium, .extraLarge], ["en", "vi"])
    func restoredStrip(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let scale = size.scale
        let names = Self.names(language)
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let fixture = TerminalTestFixture()
            let folder = fixture.projectRoot.appending(path: "Sources", directoryHint: .isDirectory)
            fixture.settings.set([TerminalTabsRecord(
                project: fixture.projectRoot,
                tabs: [
                    TerminalTabRecord(customName: names.first, folder: folder),
                    TerminalTabRecord(customName: nil, folder: folder),
                    TerminalTabRecord(customName: names.third, folder: nil),
                ],
                selectedIndex: 2
            )], for: AppSettings.terminalOpenTabs)
            fixture.sessionProvider.queued = ["zsh — Sources", names.sessionTitle, "zsh — kite"]
                .map { FakeTerminalSession(title: $0) }
            await fixture.loader.load()
            let strip = fixture.makeViewModel(memory: fixture.memory(existingFolders: [folder]))
            await strip.activate()
            #expect(strip.tabs.map(\.customName) == [names.first, nil, names.third])
            let width = (Self.stripWidth * scale.factor).rounded()
            let content = TerminalTabBarView(viewModel: strip)
                .frame(width: width, alignment: .leading)
                .environment(\.controlActiveState, .key)
                .padding(.vertical, Self.rowGap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
                .appTheme(TextSizeSnapshotTests.theme(size))
                .environment(\.locale, Locale(identifier: language))
            let height = scale.length(Layout.terminalHeaderHeight) + 2 * Self.rowGap
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance, size: NSSize(width: width, height: height)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window, name: "p-restore-strip-\(size.rawValue)-\(language)", appearance: appearanceName, in: directory
            )
            strip.terminateAll()
            window.close()
        }
    }
}
