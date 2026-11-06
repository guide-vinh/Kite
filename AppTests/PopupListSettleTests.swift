import AppKit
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
    /// The finest pixel grid the check accepts: half a point, a Retina window's.
    private static let pixelsPerPoint: CGFloat = 2
    /// The render's selection: the second file's second line.
    private static let renderSelection = 4
    /// The project's last result line, which never fits at the minimum window without scrolling.
    private static let lastLine = 10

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

    @Test func theListLandsOnThePixelGrid() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.typicalSize, project: project, selection: Self.renderSelection)
        defer { opened.close() }
        let origin = opened.clip.bounds.origin
        #expect(origin.x == 0)
        #expect((origin.y * Self.pixelsPerPoint).rounded() == origin.y * Self.pixelsPerPoint, "\(origin)")
    }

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

    @Test func theLastRowLandsOnTheMaximum() async throws {
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let opened = try await open(size: Self.typicalSize, project: project, selection: 0)
        defer { opened.close() }
        try await opened.press(1, times: opened.lineCount - 1)
        #expect(opened.clip.bounds.origin.y == opened.maximumOrigin)
    }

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
}
