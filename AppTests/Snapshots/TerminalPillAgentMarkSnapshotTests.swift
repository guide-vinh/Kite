import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// POL2 evidence (`KITE_SNAPSHOT_DIR`, `pol2-pill-marks-<light|dark>.png`): each agent's own mark on its terminal pill
/// (`TerminalAgentKind.markSymbol`). Rows: Claude Code selected, then Codex, then a Custom command (no agent Kite
/// knows: the running dot); Codex selected; Codex working (the ring around its glyph) next to a working Claude Code.
/// Fake sessions only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalPillAgentMarkSnapshotTests {
    private static let rowGap: CGFloat = 12
    private static let header: CGFloat = 560
    private static let titles = ["Claude Code", "Codex", "Custom"]

    /// A strip of the three tabs: the first runs Claude Code, the second Codex, the third the custom command.
    private func strip(selecting index: Int, working: Bool = false) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        let sessions = Self.titles.map { FakeTerminalSession(title: "zsh — \($0)") }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(Self.titles.count, in: terminal)
        terminal.claudeTabIDs = [terminal.tabs[0].id]
        terminal.codexTabIDs = [terminal.tabs[1].id]
        terminal.select(id: terminal.tabs[index].id)
        if working {
            sessions[0].simulateAgentSignal(.progress(.indeterminate))
            sessions[1].simulateAgentSignal(.progress(.indeterminate))
        }
        return terminal
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func eachAgentsMarkOnItsPill() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let rows = await [strip(selecting: 0), strip(selecting: 1), strip(selecting: 2, working: true)]
            let content = VStack(alignment: .leading, spacing: Self.rowGap) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    TerminalTabBarView(viewModel: row).frame(width: Self.header)
                }
            }
            .padding(.vertical, Self.rowGap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
            let height = CGFloat(rows.count) * (Layout.terminalHeaderHeight.base + Self.rowGap) + Self.rowGap
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance, size: NSSize(width: Self.header, height: height)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window,
                name: "pol2-pill-marks",
                appearance: appearanceName,
                in: directory
            )
            rows.forEach { $0.terminateAll() }
            window.close()
        }
    }
}
