import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// UX2-06: the Command History card sits on the terminal panel (under its header, at most the panel's width), not
/// centred over the editor; with no panel it keeps Quick Open's place.
@MainActor
@Suite(.serialized)
struct CommandHistoryCardPlacementTests {
    private static let window = CGSize(width: 1100, height: 720)

    private func geometry(panel: CGRect?, window: CGSize = Self.window) -> CommandHistoryCardGeometry {
        CommandHistoryCardGeometry(
            window: window, panel: panel, preferredWidth: 640, headerHeight: 36, fixedHeight: 86,
            minimumListHeight: 124, fallbackTop: 120, edgeMargin: 16
        )
    }

    @Test func aWidePanelCentresTheCardUnderItsHeader() {
        let panel = CGRect(x: 330, y: 370, width: 760, height: 340)
        let placement = geometry(panel: panel).placement
        #expect(placement.width == 640)
        #expect(placement.origin.x == panel.midX - 320)
        #expect(placement.origin.y == panel.minY + 36)
        #expect(placement.maxHeight == 212) // 720 - 406 (top) - 16 (margin) - 86 (field and footer)
    }

    @Test func aNarrowPanelCapsTheWidth() {
        let panel = CGRect(x: 330, y: 300, width: 400, height: 400)
        let placement = geometry(panel: panel).placement
        #expect(placement.width == 368) // 400 less 16 on each side
        #expect(placement.origin.x == panel.minX + 16)
    }

    @Test func aShortPanelMovesTheCardUpToKeepThreeRows() {
        let panel = CGRect(x: 330, y: 600, width: 760, height: 110)
        let placement = geometry(panel: panel).placement
        #expect(placement.origin.y == 494) // 720 - 16 - 86 - 124
        #expect(placement.maxHeight == 124)
    }

    @Test func neverAboveQuickOpensTop() {
        let maximized = CGRect(x: 8, y: 8, width: 1084, height: 704)
        #expect(geometry(panel: maximized).placement.origin.y == 120)
        // The minimum window height: up from the panel (336) to keep three rows (420 - 16 - 86 - 124), still below 120.
        let tiny = geometry(
            panel: CGRect(x: 0, y: 300, width: 600, height: 100),
            window: CGSize(width: 600, height: 420)
        )
        #expect(tiny.placement.origin.y == 194)
    }

    @Test func noPanelKeepsQuickOpensPlace() {
        for panel in [nil, CGRect(x: 330, y: 400, width: 0, height: 0)] {
            let placement = geometry(panel: panel).placement
            #expect(placement.origin == CGPoint(x: (1100 - 640) / 2, y: 120))
        }
    }

    /// The real project window: the card's frame lies inside the terminal panel, below its header.
    @Test func theCardSitsOnTheTerminalPanelInTheRealWindow() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: URL(filePath: "/projects/maple", directoryHint: .isDirectory))
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let probe = PopupCardFrameProbe()
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).environment(\.popupCardFrameProbe, probe),
            appearance: .darkAqua
        )
        defer {
            window.close()
            workspace.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        workspace.showCommandHistory()
        await workspace.commandHistory.lastTask?.value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let panel = try #require(workspace.commandHistory.panelFrameProvider?())
        let card = try #require(probe.frame)
        #expect(card.minX >= panel.minX - 0.5 && card.maxX <= panel.maxX + 0.5, "card \(card) panel \(panel)")
        let header = Layout.terminalHeaderHeight.base
        #expect(card.minY >= panel.minY + header - 0.5, "the tab strip stays visible: card \(card) panel \(panel)")
        #expect(abs(card.midX - panel.midX) < 1, "centred on the panel")
    }
}
