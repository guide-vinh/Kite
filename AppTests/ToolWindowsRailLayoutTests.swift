import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The tool windows (step 25 round B) with the project rail extras (expanded rail, its 880 pt minimum window): every
/// tool window hidden still gives the editor the whole window after the rail (which stays visible), a rail toggled
/// while the sidebar is hidden does not change the stored sidebar width once the sidebar is shown again, and the Find
/// in Files popup fits the expanded rail's minimum window.
@MainActor
struct ToolWindowsRailLayoutTests {
    private static let tolerance: CGFloat = 1

    private func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) <= Self.tolerance
    }

    /// The editor's scroll view in window coordinates, once the editor is on screen.
    private func editorFrame(in window: NSWindow) -> NSRect? {
        window.layoutIfNeeded()
        guard let contentView = window.contentView,
              let textView = HostedEditor.firstTextView(in: contentView),
              let scrollView = textView.enclosingScrollView,
              !scrollView.isHiddenOrHasHiddenAncestor
        else {
            return nil
        }
        return scrollView.convert(scrollView.bounds, to: nil)
    }

    /// The window's vertical split view (sidebar | main area).
    private func columnSplit(in window: NSWindow) -> NSSplitView? {
        window.layoutIfNeeded()
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let split = view as? NSSplitView, split.isVertical, split.arrangedSubviews.count > 1 {
                return split
            }
            pending += view.subviews
        }
        return nil
    }

    /// The width of the window's leading split view column (the sidebar; the rail is the shell's own column before
    /// the split view since step 27); `nil` while it is collapsed (a collapsed column keeps its frame).
    private func sidebarColumnWidth(in window: NSWindow) -> CGFloat? {
        guard let split = columnSplit(in: window), let column = split.arrangedSubviews.first,
              !split.isSubviewCollapsed(column)
        else {
            return nil
        }
        return column.frame.width
    }

    @Test func editorFillsTheExpandedRailMinimumWindowWithEveryToolWindowHidden() async throws {
        let harness = try await MinimumWindowHarness.make(
            textSize: .medium, bottomPanelHeight: nil, sidebarVisible: false, terminalVisible: false,
            railExpanded: true
        )
        #expect(harness.rail.rail.isExpanded)
        harness.project.fixture.textFiles.setText(
            EditorSnapshotSample.swiftSource, at: MinimumWindowHarness.swiftFile,
            fingerprint: FakeTextFileService.fingerprint(1)
        )
        await harness.workspace.select(MinimumWindowHarness.swiftFile).value
        let bounds = harness.contentBounds
        #expect(isClose(bounds.width, harness.rail.rail.windowMinWidth(at: .medium)), "window \(bounds)")
        let filled = await Poll.until {
            guard let frame = editorFrame(in: harness.window) else { return false }
            // The rail stays visible with the sidebar hidden (its own shell column, user decision "collapsed, always
            // visible"); the main panel starts after it, inside the shell gutters.
            let leading = bounds.minX + harness.rail.rail.columnWidth(at: .medium) + Layout.panelGutter
            return isClose(frame.minX, leading) && isClose(frame.maxX, bounds.maxX - Layout.panelGutter)
                && isClose(frame.minY, Layout.panelGutter)
        }
        #expect(filled, "editor \(String(describing: editorFrame(in: harness.window))), window \(bounds)")
        await harness.close()
    }

    /// The split view returns a column to its last user-set width when its limits change, so the divider is dragged
    /// first: the stored (dragged) sidebar width must survive a rail toggle made while the sidebar column is hidden.
    @Test func railToggledWhileTheSidebarIsHiddenKeepsTheStoredSidebarWidth() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let content = ProjectWindowContent(viewModel: workspace).environment(\.projectRail, rail.rail)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        let dragged = Layout.sidebarDefaultWidth + Self.dividerMove
        #expect(await waitForColumn(Layout.sidebarDefaultWidth, in: window))
        columnSplit(in: window)?.setPosition(CGFloat(dragged), ofDividerAt: 0)
        #expect(await Poll.until { abs(workspace.layout.sidebarWidth - dragged) <= Double(Self.tolerance) })
        workspace.toolWindows.hide(.files)
        #expect(!workspace.toolWindows.isSidebarVisible)
        #expect(await Poll.until { sidebarColumnWidth(in: window) == nil }, "the column did not collapse")
        rail.rail.setExpanded(true)
        let reopened = await Poll.until(timeout: Self.settle) {
            sidebarColumnWidth(in: window) != nil
        }
        #expect(!reopened, "the hidden column opened: \(String(describing: sidebarColumnWidth(in: window)))")
        workspace.toolWindows.show(.files)
        // The rail is its own shell column, outside the split view (step 27); beside the expanded rail the sidebar
        // gives
        // way so the main area keeps `Layout.mainAreaTerminalWidth` (UX2-01), never below its minimum.
        let room = Double(window.contentLayoutRect.width) - rail.rail.columnWidth(at: .medium)
            - Layout.mainAreaTerminalWidth
        let expected = min(dragged, max(Layout.sidebarMinWidth, room))
        #expect(
            await waitForColumn(expected, in: window),
            "column \(String(describing: sidebarColumnWidth(in: window))), expected \(expected)"
        )
        await workspace.layout.flushPendingSave()
        #expect(abs(workspace.layout.sidebarWidth - dragged) <= Double(Self.tolerance))
        rail.stop()
        await project.close()
        window.close()
    }

    /// How long the hidden sidebar column is watched after the rail toggle.
    private static let settle: Duration = .milliseconds(300)
    /// How far the divider is dragged before the rail is toggled.
    private static let dividerMove: Double = 40

    private func waitForColumn(_ width: Double, in window: NSWindow) async -> Bool {
        await Poll.until {
            sidebarColumnWidth(in: window).map { isClose($0, CGFloat(width)) } ?? false
        }
    }

    @Test func findPopupFitsTheExpandedRailMinimumWindow() {
        let rail = ProjectRailFixture()
        rail.rail.setExpanded(true)
        let window = CGSize(width: rail.rail.windowMinWidth(at: .medium), height: Layout.windowMinHeight.base)
        let card = FindPopupGeometry.cardSize(in: window)
        #expect(card.width == min(Layout.findPopupWidth.base, window.width - 2 * Layout.findPopupWindowMargin))
        #expect(card.width > 0 && card.height >= Layout.findPopupMinHeight.base)
        #expect(card.height <= window.height - 2 * Layout.findPopupVerticalWindowMargin)
        rail.stop()
    }
}
