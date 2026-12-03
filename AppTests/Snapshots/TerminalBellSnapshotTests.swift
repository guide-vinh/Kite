import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `bell-<theme>-<text size>-<appearance>.png`): the terminal tab strip
/// with the bell's flash (held at its peak: a render cannot show the motion) and its mark, next to every state mark
/// (running, Claude, exited), with a long title and in the narrowest strip (12 pills at their minimum width,
/// scrolling). Fake sessions only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalBellSnapshotTests {
    private static let themes: [ThemeID] = [AppSettings.appTheme.defaultValue, .graphite]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let rowGap: CGFloat = 12
    private static let longTitle = "zsh — lantern-orchard-quarterly-archive-migration-toolkit"
    private static let narrowTabCount = 12

    private func strip(
        titles: [String],
        configure: (TerminalTabsViewModel, [FakeTerminalSession]) -> Void
    ) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        let sessions = titles.map { FakeTerminalSession(title: $0) }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(titles.count, in: terminal)
        configure(terminal, sessions)
        return terminal
    }

    /// Selected tab flashing (no mark), a tab flashing with its mark, and a marked tab next to a running dot.
    private func flashAndMarkRow() async -> TerminalTabsViewModel {
        await strip(titles: ["zsh — flashing", "zsh — flash and mark", "zsh — mark"]) { terminal, sessions in
            terminal.bellReduceMotion = { false }
            sessions[0].simulateBell()
            sessions[1].simulateBell()
            terminal.bellReduceMotion = { true }
            sessions[2].simulateBell()
        }
    }

    /// The mark next to the state marks: the Claude sparkle, the exited stop circle, and a long title.
    private func stateMarksRow() async -> TerminalTabsViewModel {
        await strip(titles: ["zsh", "claude", "finished", Self.longTitle]) { terminal, sessions in
            terminal.bellReduceMotion = { true }
            let claudeTab = terminal.tabs[1]
            terminal.noteForegroundActivity([TerminalBusyTab(
                tabID: claudeTab.id, title: claudeTab.title, processNames: ["claude"], includesClaude: true
            )])
            sessions[1].simulateBell()
            sessions[2].simulateExit(.exited(0))
            sessions[2].simulateBell()
            sessions[3].simulateBell()
        }
    }

    private func narrowRow() async -> TerminalTabsViewModel {
        await strip(titles: (1 ... Self.narrowTabCount).map { "zsh — tab \($0)" }) { terminal, sessions in
            terminal.bellReduceMotion = { true }
            sessions.dropFirst().forEach { $0.simulateBell() }
        }
    }

    private func render(
        theme: ThemeID, size: UITextSize, appearance: (String, NSAppearance.Name), in directory: URL
    ) async throws {
        var strips = await [flashAndMarkRow(), stateMarksRow()]
        await strips.append(narrowRow())
        let palette = Palette(theme: theme)
        let header = size.scale.length(Layout.terminalHeaderHeight)
        let content = VStack(spacing: Self.rowGap) {
            ForEach(Array(strips.enumerated()), id: \.offset) { _, strip in
                TerminalTabBarView(viewModel: strip, freezesBellFlash: true)
            }
        }
        .padding(.vertical, Self.rowGap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(palette.terminalBackground)
        .environment(\.palette, palette)
        .environment(\.uiScale, size.scale)
        .environment(\.controlActiveState, .key) // Render windows are not key: the pills would be dimmed to 0.4.
        let windowSize = NSSize(
            width: Layout.windowDefaultWidth,
            height: CGFloat(strips.count) * (header + Self.rowGap) + Self.rowGap
        )
        let window = SnapshotRenderer.window(with: content, appearance: appearance.1, size: windowSize)
        let name = "bell-\(theme.assetNamespace)-\(size.rawValue)"
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.0, in: directory)
        strips.forEach { $0.terminateAll() }
        window.close()
    }

    @Test func bellMarksAndFlash() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for appearance in matrix.with(size: size, in: Self.sizes).appearances() {
                    try await render(theme: theme, size: size, appearance: appearance, in: directory)
                }
            }
        }
    }
}
