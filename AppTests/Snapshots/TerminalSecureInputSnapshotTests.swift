import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import TerminalUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for FR-TERM-88: the terminal tab strip with the secure input lock on the
/// focused tab at a password prompt (a short title next to two plain tabs, and a long truncated title in a narrow
/// strip), files `secure-input-strip-<size>-<appearance>.png`; and Settings → Shell with its new switch, files
/// `secure-input-shell-<language>-<appearance>.png`. The reduced matrix renders the normal variant (light, Medium,
/// English) and the worst (dark, Extra Large, Vietnamese). Fake sessions and a fake secure input only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalSecureInputSnapshotTests {
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let languages = ["en", "vi"]
    private static let rowGap: CGFloat = 12
    private static let narrowWidth: CGFloat = 420
    private static let shellPaneSize = NSSize(width: Layout.settingsWindowWidth.base, height: 900)
    private static let longTitle = "ssh — deploy@lantern-orchard-build-host-quarterly-archive"

    /// A strip of `titles` whose first tab is focused at a password prompt, with secure input on for it.
    private func strip(titles: [String]) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        let sessions = titles.map { FakeTerminalSession(title: $0) }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(titles.count, in: terminal)
        terminal.connectSecureInput(TerminalSecureInputCoordinator(
            controller: FakeSecureEventInput()
        ))
        terminal.secretPromptWatch.isInKeyWindow = { _ in true }
        sessions[0].isAtSecretPromptResult = true
        if let first = terminal.tabs.first {
            terminal.updateFocus(tabID: first.id, isFocused: true)
        }
        return terminal
    }

    private func renderStrip(size: UITextSize, appearance: RenderMatrix.Appearance, in directory: URL) async throws {
        let strips = await [
            strip(titles: ["ssh — deploy@build-host", "zsh — Packages", "zsh"]),
            strip(titles: [Self.longTitle, "zsh — Kite"]),
        ]
        for strip in strips {
            #expect(strip.tabs.first.map { strip.showsSecureInput(tabID: $0.id) } == true)
        }
        let palette = Palette(theme: AppSettings.appTheme.defaultValue)
        let header = size.scale.length(Layout.terminalHeaderHeight)
        let content = VStack(alignment: .leading, spacing: Self.rowGap) {
            TerminalTabBarView(viewModel: strips[0])
            TerminalTabBarView(viewModel: strips[1])
                .frame(width: Self.narrowWidth)
        }
        .padding(.vertical, Self.rowGap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.terminalBackground)
        .environment(\.palette, palette)
        .environment(\.uiScale, size.scale)
        .environment(\.controlActiveState, .key) // Render windows are not key: the pills would be dimmed.
        let windowSize = NSSize(
            width: Layout.windowDefaultWidth, height: CGFloat(strips.count) * (header + Self.rowGap) + Self.rowGap
        )
        let window = SnapshotRenderer.window(with: content, appearance: appearance.appearance, size: windowSize)
        let name = "secure-input-strip-\(size.rawValue)"
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.name, in: directory)
        strips.forEach { $0.terminateAll() }
        window.close()
    }

    private func renderShell(language: String, appearance: RenderMatrix.Appearance, in directory: URL) async throws {
        let store = FakeSettingsStore()
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let view = ShellSettingsView()
            .padding(Layout.panelGutter)
            .background { ShellGlassBackground() }
            .appTheme(settings)
            .environment(TerminalEngineSettingsViewModel(store: store))
            .environment(TerminalBehaviorSettingsViewModel(store: store))
            .environment(TerminalNotificationSettingsViewModel(
                store: store, poster: FakeLocalNotificationPoster(status: .notDetermined),
                opener: FakeExternalURLOpener()
            ))
            .environment(\.locale, Locale(identifier: language))
        let window = SnapshotRenderer.window(with: view, appearance: appearance.appearance, size: Self.shellPaneSize)
        let name = "secure-input-shell-\(language)"
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.name, in: directory)
        window.close()
    }

    @Test func secureInputLockAndSwitch() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for appearance in matrix.with(size: size, in: Self.sizes).appearances() {
                try await renderStrip(size: size, appearance: appearance, in: directory)
            }
        }
        for language in matrix.languages(Self.languages) {
            for appearance in matrix.with(language: language, in: Self.languages).appearances() {
                try await renderShell(language: language, appearance: appearance, in: directory)
            }
        }
    }
}
