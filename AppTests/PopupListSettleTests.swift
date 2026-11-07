import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 30, fix round 1: under an affine `.scaleEffect` a selection made while the card appeared jumped the list (the
/// first group hidden, past the end) and left a sub-pixel origin. The list must move only as far as the selection
/// needs. The clip's rest origin is minus the top content margin, and its largest `scrollTo` origin is the document
/// height minus the viewport.
@MainActor
struct PopupListSettleTests {
    private static let typicalSize = NSSize(width: 1400, height: 900)
    private static let minimumSize = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
    /// The render's selection: the second file's second line.
    private static let renderSelection = 4
    /// The project's last result line, which never fits at the minimum window without scrolling.
    private static let lastLine = 10
    /// A scale part-way through the card's appear animation.
    private static let heldScale: CGFloat = 0.99
    /// More branches than the branch popup's list shows at once.
    private static let branchCount = 3 * Int(Layout.branchPopupVisibleRows)

    @MainActor
    private struct Opened {
        let find: FindInFilesViewModel
        let clip: NSClipView
        let close: () -> Void

        var restOrigin: CGFloat {
            -clip.contentInsets.top
        }

        var maximumOrigin: CGFloat {
            (clip.documentView?.frame.height ?? 0) - clip.bounds.height
        }

        var lineCount: Int {
            FindResultSelection.lines(in: find.groups).count
        }

        /// One ↑/↓ at a time, as the keyboard does, each applied before the next.
        func press(_ delta: Int, times: Int) async throws {
            for _ in 0 ..< times {
                find.moveSelection(by: delta)
                try await Task.sleep(for: SnapshotRenderer.settleTime)
            }
        }
    }

    /// Opens the popup and searches; `selection` lines down is selected while the card appears, or before it opens
    /// with `selectsBeforeOpening` (a search kept from the last opening).
    private func open(
        size: NSSize,
        project: FindPopupSnapshotProject,
        selection: Int,
        selectsBeforeOpening: Bool = false
    ) async throws -> Opened {
        let workspace = await project.makeWorkspace()
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace), appearance: .aqua, size: size
        )
        let find = workspace.findInFiles
        if !selectsBeforeOpening {
            workspace.showFindInFiles()
        }
        find.isCaseSensitive = true
        find.showsFilters = true
        find.includeText = "*.swift"
        find.excludeText = "*Tests.swift"
        find.query = "viewModel"
        await find.searchNow().value
        #expect(find.groups.map(\.matches.count) == [3, 3, 2, 3])
        find.moveSelection(by: selection)
        if selectsBeforeOpening {
            workspace.showFindInFiles()
        }
        let root = try #require(window.contentView)
        #expect(await Poll.until { PopupSettledProbe.hasCard(under: root) })
        #expect(await Poll.until { PopupSettledProbe.isSettled(under: root) })
        #expect(await Poll.until { PopupSettledProbe.findListClip(under: root) != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let clip = try #require(PopupSettledProbe.findListClip(under: root))
        return Opened(find: find, clip: clip) {
            workspace.close()
            window.close()
        }
    }

    @Test func aSelectionThatFitsLeavesTheListAtRest() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.typicalSize, project: project, selection: Self.renderSelection)
        defer { opened.close() }
        #expect(opened.clip.bounds.origin.y == opened.restOrigin)
    }

    @Test func openingDoesNotScrollToASelectionMadeBefore() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(
            size: Self.minimumSize, project: project, selection: Self.lastLine, selectsBeforeOpening: true
        )
        defer { opened.close() }
        #expect(opened.clip.bounds.origin.y == opened.restOrigin)
    }

    /// Cause C's own condition, forced: a card held part-way through its scale. Under an affine scale SwiftUI gives the
    /// AppKit views inside the scaled size, which is what leaves a list off the pixel grid.
    @Test func aScaledCardLeavesItsAppKitViewsAtTheirOwnSize() async throws {
        let side: CGFloat = 200
        let window = HostingWindowFactory.makeWindow(
            with: ScrollView { Color.clear.frame(height: 2 * side) }
                .frame(width: side, height: side)
                .modifier(PopupCardScaleEffect(scale: Self.heldScale)),
            size: NSSize(width: 2 * side, height: 2 * side)
        )
        defer { window.close() }
        let root = try #require(window.contentView)
        #expect(await Poll.until { Self.scrollView(under: root) != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let scrollView = try #require(Self.scrollView(under: root))
        #expect(scrollView.convert(scrollView.bounds, to: nil).size == NSSize(width: side, height: side))
    }

    /// Guard, not a proof of the fix: main's at-rest moves were already right (report 30, fix round 1).
    @Test func atTheMinimumWindowTheSelectionIsScrolledToAndNoFurther() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.minimumSize, project: project, selection: Self.renderSelection)
        defer { opened.close() }
        let origin = opened.clip.bounds.origin.y
        #expect(origin > opened.restOrigin)
        #expect(origin <= opened.maximumOrigin)
        // Header, 3 lines, header, then the selected row (the render's second file's second line).
        let rowHeight = Layout.findResultRowHeight.base
        let headerHeight = Layout.findFileRowHeight.base
        let rowTop = 2 * headerHeight + CGFloat(Self.renderSelection) * rowHeight
        #expect(rowTop >= origin)
        #expect(rowTop + rowHeight <= origin + opened.clip.bounds.height)
    }

    /// Guard, not a proof of the fix: main's at-rest moves were already right (report 30, fix round 1).
    @Test func theLastRowLandsOnTheMaximum() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.typicalSize, project: project, selection: 0)
        defer { opened.close() }
        try await opened.press(1, times: opened.lineCount - 1)
        #expect(opened.clip.bounds.origin.y == opened.maximumOrigin)
    }

    /// Guard, not a proof of the fix: main's at-rest moves were already right (report 30, fix round 1).
    @Test func goingBackToAVisibleRowDoesNotMoveTheList() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.typicalSize, project: project, selection: 0)
        defer { opened.close() }
        try await opened.press(1, times: opened.lineCount - 1)
        let origin = opened.clip.bounds.origin.y
        try await opened.press(-1, times: 1)
        #expect(opened.clip.bounds.origin.y == origin)
    }

    // MARK: Quick Open, the project switcher and the branch popup

    /// A selection made while the card is held "appearing" (`gate`) does not move the list; it is scrolled to once the
    /// card has settled.
    private func expectScrollWaitsForTheCard(
        gate: PopupSettleGate, window: NSWindow, select: () -> Void
    ) async throws {
        defer { window.close() }
        let root = try #require(window.contentView)
        #expect(await Poll.until { Self.scrollView(under: root) != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let clip = try #require(Self.scrollView(under: root)).contentView
        let rest = clip.bounds.origin.y
        select()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(clip.bounds.origin.y == rest, "no scroll while the card appears")
        gate.hasSettled = true
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(clip.bounds.origin.y > rest, "scrolled to the selection once settled")
    }

    @Test func quickOpenScrollsOnlyOnceTheCardHasSettled() async throws {
        let card = try await PopupCardWindow.make(.recentfiles, textSize: .medium)
        let quickOpen = card.workspace.quickOpen
        #expect(await Poll.until { quickOpen.rows.count > 1 })
        let gate = PopupSettleGate()
        let window = HostingWindowFactory.makeWindow(
            with: PopupSettleHost(gate: gate, contentHeight: 0) {
                QuickOpenResults(viewModel: quickOpen, icons: card.workspace.icons)
            },
            size: Self.minimumSize
        )
        try await expectScrollWaitsForTheCard(gate: gate, window: window) {
            quickOpen.moveSelection(by: quickOpen.rows.count - 1)
        }
        await card.close()
    }

    @Test func theSwitcherScrollsOnlyOnceTheCardHasSettled() async throws {
        let hosted = try await ProjectSwitcherWindow.make()
        hosted.open()
        let switcher = hosted.viewModel
        #expect(await Poll.until { !switcher.sections.isEmpty })
        let gate = PopupSettleGate()
        let window = HostingWindowFactory.makeWindow(
            with: PopupSettleHost(gate: gate, contentHeight: 0) {
                ProjectSwitcherResults(viewModel: switcher, sections: switcher.sections)
            },
            size: Self.minimumSize
        )
        try await expectScrollWaitsForTheCard(gate: gate, window: window) {
            switcher.moveSelection(by: switcher.sections.flatMap(\.rows).count - 1)
        }
        await hosted.close()
    }

    @Test func theBranchListScrollsOnlyOnceTheCardHasSettled() async throws {
        var options = BranchSnapshotWindow.Options()
        options.branches = (0 ..< Self.branchCount).map { index in
            GitBranch(
                name: "branch-\(index)", isCurrent: index == 0, upstream: nil, lastCommitDate: Date(),
                subject: "subject", shortOID: "a1b2c3d"
            )
        }
        let hosted = try #require(await BranchSnapshotWindow(options))
        await hosted.open()
        let popup = hosted.popup
        #expect(await Poll.until { popup.content.rows.count == Self.branchCount })
        let gate = PopupSettleGate()
        let window = HostingWindowFactory.makeWindow(
            with: PopupSettleHost(gate: gate, contentHeight: 0) {
                BranchPopupListView(viewModel: popup, room: Self.minimumSize.height)
            },
            size: Self.minimumSize
        )
        try await expectScrollWaitsForTheCard(gate: gate, window: window) {
            popup.moveSelection(by: Self.branchCount - 1)
        }
        await hosted.close()
    }

    private static func scrollView(under view: NSView) -> NSScrollView? {
        (view as? NSScrollView) ?? view.subviews.lazy.compactMap(scrollView(under:)).first
    }
}
