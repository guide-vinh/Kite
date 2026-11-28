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

    /// RV1 R1: at Extra Large in Vietnamese, in the minimum window and the default one, the card with a one-line and a
    /// two-line notice row (as `CommandHistoryNoteRow` measures at the card's width) ends inside the room it is given
    /// (the window less its bottom margin); without a notice the place is the one the field and the footer give.
    @Test(arguments: [false, true])
    func theNoticeRowIsCountedSoTheFooterStaysInTheWindow(minimumWindow: Bool) {
        let scale = UITextSize.extraLarge.scale
        let window = minimumWindow
            ? CGSize(width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight))
            : Self.window
        let panel = CGRect(x: 0, y: window.height / 2, width: window.width, height: window.height / 2)
        let bare = realGeometry(window: window, panel: panel, scale: scale, noticeHeight: 0)
        let oneLine = noticeHeight(.recordingOff, width: bare.placement.width, scale: scale)
        let twoLines = noticeHeight(Self.unavailable, width: bare.placement.width, scale: scale)
        #expect(oneLine > 0)
        #expect(twoLines > oneLine, "the second notice wraps: \(oneLine) vs \(twoLines)")
        let roomBottom = window.height - Layout.findPopupVerticalWindowMargin
        for notice in [0, oneLine, twoLines] {
            let geometry = realGeometry(window: window, panel: panel, scale: scale, noticeHeight: notice)
            let placement = geometry.placement
            let list = min(PopupGeometry.listBudget(scale: scale), placement.maxHeight)
            let bottom = placement.origin.y + geometry.fixedHeight + notice + list
            #expect(bottom <= roomBottom + 0.5, "notice \(notice): card ends at \(bottom), room ends at \(roomBottom)")
        }
        #expect(bare.placement.maxHeight == PopupGeometry.room(
            contentHeight: window.height, top: bare.placement.origin.y, fixedHeight: bare.fixedHeight
        ), "without a notice the list's room is the field's and the footer's, as before")
    }

    /// The install error's notice of the snapshots, long enough to wrap at Extra Large.
    private static let unavailable = CommandHistoryNotice.integrationUnavailable(
        .cannotWrite(folder: FileManager.default.temporaryDirectory.appending(path: "zsh"))
    )

    /// The overlay's geometry (`CommandHistoryOverlay.placement(in:)`) at `scale`.
    private func realGeometry(
        window: CGSize, panel: CGRect, scale: UIScale, noticeHeight: CGFloat
    ) -> CommandHistoryCardGeometry {
        let rows = scale.length(Layout.quickOpenRowHeight) * Layout.commandHistoryMinimumVisibleRows
        return CommandHistoryCardGeometry(
            window: window, panel: panel, preferredWidth: scale.length(Layout.quickOpenWidth),
            headerHeight: scale.length(Layout.terminalHeaderHeight),
            fixedHeight: PopupGeometry.fixedHeight(scale: scale), noticeHeight: noticeHeight,
            minimumListHeight: rows + 2 * scale.length(Layout.popupRowInset),
            fallbackTop: Layout.popupTopFromWindowTop, edgeMargin: Layout.popupHorizontalWindowMargin
        )
    }

    /// The Vietnamese notice row's height at `width`.
    private func noticeHeight(_ notice: CommandHistoryNotice, width: CGFloat, scale: UIScale) -> CGFloat {
        let locale = Locale(identifier: "vi")
        let text = CommandHistoryText.notice(notice, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        let row = CommandHistoryNoteRow(text: text)
            .environment(\.uiScale, scale)
            .frame(width: width)
        let view = NSHostingView(rootView: row)
        view.setFrameSize(view.fittingSize)
        view.layoutSubtreeIfNeeded()
        return view.fittingSize.height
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
