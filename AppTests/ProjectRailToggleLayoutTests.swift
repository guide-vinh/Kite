import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Expanding / collapsing the rail in a live (hosted) project window (brief 28b fix rounds 1 and 2).
///
/// F3: the sidebar keeps its stored width beside the rail in both modes (`SplitViewDividerPositioner` moves the
/// split view's divider after each toggle), the stored width is unchanged, and a divider move afterwards is stored.
/// F1: expanding in a window at the minimum size widens the window to the expanded minimum, and the rail, the sidebar
/// and the main area all keep their minimums.
@MainActor
struct ProjectRailToggleLayoutTests {
    private static let tolerance: CGFloat = 1

    /// The window's vertical split view (rail column + sidebar | main area).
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

    /// The width of the window's leading split view column (rail column + sidebar).
    private func sidebarColumnWidth(in window: NSWindow) -> CGFloat? {
        columnSplit(in: window)?.arrangedSubviews.first?.frame.width
    }

    private func waitForColumn(_ width: CGFloat, in window: NSWindow) async -> Bool {
        await Poll.until {
            guard let column = sidebarColumnWidth(in: window) else {
                return false
            }
            return abs(column - width) <= Self.tolerance
        }
    }

    @Test func toggleKeepsTheStoredSidebarWidth() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let content = ProjectWindowContent(viewModel: workspace).environment(\.projectRail, rail.rail)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        let sidebar = CGFloat(Layout.sidebarDefaultWidth)
        let collapsedColumn = sidebar + CGFloat(rail.rail.columnWidth)
        #expect(
            await waitForColumn(collapsedColumn, in: window),
            "collapsed: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        rail.rail.setExpanded(true)
        let expandedColumn = sidebar + CGFloat(rail.rail.columnWidth)
        #expect(
            await waitForColumn(expandedColumn, in: window),
            "expanded: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        await workspace.layout.flushPendingSave()
        #expect(abs(workspace.layout.sidebarWidth - Layout.sidebarDefaultWidth) <= Self.tolerance)
        #expect(project.fixture.store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        rail.rail.setExpanded(false)
        #expect(
            await waitForColumn(collapsedColumn, in: window),
            "collapsed again: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        await workspace.layout.flushPendingSave()
        #expect(abs(workspace.layout.sidebarWidth - Layout.sidebarDefaultWidth) <= Self.tolerance)
        #expect(project.fixture.store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        #expect(await dividerMovesAreStored(in: window, workspace: workspace, railColumn: rail.rail.columnWidth))
        rail.stop()
        await project.close()
        window.close()
    }

    /// Moves the sidebar divider as a drag does and waits for the new sidebar width to be stored: reports are not
    /// left suppressed after a leading width change.
    private func dividerMovesAreStored(
        in window: NSWindow, workspace: WorkspaceViewModel, railColumn: Double
    ) async -> Bool {
        guard let split = columnSplit(in: window), let column = split.arrangedSubviews.first?.frame.width else {
            return false
        }
        let target = column + Self.dividerMove
        split.setPosition(target, ofDividerAt: 0)
        return await Poll.until {
            abs(workspace.layout.sidebarWidth - (Double(target) - railColumn)) <= Double(Self.tolerance)
        }
    }

    /// How far `dividerMovesAreStored` moves the divider.
    private static let dividerMove: CGFloat = 20

    /// A window at the collapsed minimum whose hosting controller reports the content's minimum size to the window
    /// (as the app's project windows do), unlike `HostingWindowFactory`'s fixed-size windows.
    private func minimumSizeWindow(with content: some View) -> NSWindow {
        let size = NSSize(width: Layout.windowMinWidth, height: Layout.windowMinHeight)
        let window = HostingWindowFactory.makeWindow(with: content, size: size, appearance: .aqua)
        (window.contentViewController as? NSHostingController<AnyView>)?.sizingOptions = [.minSize]
        return window
    }

    /// The main area's split view (main over bottom panel).
    private func mainSplit(in window: NSWindow) -> NSSplitView? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let split = view as? LayoutNotifyingSplitView {
                return split
            }
            pending += view.subviews
        }
        return nil
    }

    /// Nothing is cut: the sidebar beside `railColumn` keeps its minimum, and the main area (in window coordinates)
    /// starts after the sidebar column, ends inside the window and keeps its minimum. (The split view's detail wrapper
    /// spans the whole window under the sidebar column, so its frame says nothing.)
    private func splitFits(in window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let column = sidebarColumnWidth(in: window), let main = mainSplit(in: window) else {
            return false
        }
        let frame = main.convert(main.bounds, to: nil)
        return column - railColumn >= CGFloat(Layout.sidebarMinWidth) - Self.tolerance
            && frame.minX >= column - Self.tolerance
            && frame.maxX <= window.contentLayoutRect.width + Self.tolerance
            && frame.width >= CGFloat(Layout.mainAreaMinWidth) - Self.tolerance
    }

    @Test func expandingAtTheMinimumWindowWidensItAndNothingClips() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let content = AnyView(ProjectWindowContent(viewModel: workspace).environment(\.projectRail, rail.rail))
        let window = minimumSizeWindow(with: content)
        #expect(await Poll.until { sidebarColumnWidth(in: window) != nil })
        rail.rail.setExpanded(true)
        let expandedMinimum = rail.rail.windowMinWidth
        #expect(await Poll.until { window.contentLayoutRect.width >= expandedMinimum - Self.tolerance })
        #expect(await Poll.until { splitFits(in: window, railColumn: CGFloat(rail.rail.columnWidth)) }, """
        window \(window.contentLayoutRect.width), column \(String(describing: sidebarColumnWidth(in: window))), \
        main \(String(describing: mainSplit(in: window).map { $0.convert($0.bounds, to: nil) }))
        """)
        // The sidebar keeps its stored width beside the rail once the window has widened.
        let expandedColumn = CGFloat(Layout.sidebarDefaultWidth + rail.rail.columnWidth)
        #expect(
            await waitForColumn(expandedColumn, in: window),
            "expanded: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        await workspace.layout.flushPendingSave()
        #expect(abs(workspace.layout.sidebarWidth - Layout.sidebarDefaultWidth) <= Self.tolerance)
        #expect(await dividerMovesAreStored(in: window, workspace: workspace, railColumn: rail.rail.columnWidth))
        rail.rail.setExpanded(false)
        #expect(await Poll.until { window.contentMinSize.width <= Layout.windowMinWidth + Self.tolerance })
        rail.stop()
        await project.close()
        window.close()
    }
}
