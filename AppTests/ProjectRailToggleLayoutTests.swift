import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Expanding / collapsing the rail in a live (hosted) project window (brief 28b fix rounds 1 and 2).
///
/// F3: the rail is its own shell column before the split view (`ProjectRailSidebar`), so the split view's sidebar
/// column keeps its stored width in both modes, the stored width is unchanged, and a divider move afterwards is stored.
/// F1: expanding in a window at the minimum size widens the window to the expanded minimum, and the rail, the sidebar
/// and the main area all keep their minimums.
@MainActor
struct ProjectRailToggleLayoutTests {
    private static let tolerance: CGFloat = 1

    /// The window's vertical split view (sidebar | main area; the rail column is before it).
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

    /// The width of the window's leading split view column (the sidebar alone).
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
        let collapsedColumn = sidebar
        #expect(
            await waitForColumn(collapsedColumn, in: window),
            "collapsed: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        rail.rail.setExpanded(true)
        let expandedColumn = sidebar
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
        #expect(await dividerMovesAreStored(in: window, workspace: workspace))
        rail.stop()
        await project.close()
        window.close()
    }

    /// Moves the sidebar divider as a drag does and waits for the new sidebar width to be stored: reports are not
    /// left suppressed after a leading width change.
    private func dividerMovesAreStored(
        in window: NSWindow, workspace: WorkspaceViewModel
    ) async -> Bool {
        guard let split = columnSplit(in: window), let column = split.arrangedSubviews.first?.frame.width else {
            return false
        }
        let target = column + Self.dividerMove
        split.setPosition(target, ofDividerAt: 0)
        return await Poll.until {
            abs(workspace.layout.sidebarWidth - Double(target)) <= Double(Self.tolerance)
        }
    }

    /// How far `dividerMovesAreStored` moves the divider.
    private static let dividerMove: CGFloat = 20

    /// A window at the collapsed minimum whose hosting controller reports the content's minimum size to the window
    /// (as the app's project windows do), unlike `HostingWindowFactory`'s fixed-size windows.
    private func minimumSizeWindow(with content: some View) -> NSWindow {
        let size = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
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

    /// Nothing is cut: the sidebar after `railColumn` keeps its minimum, and the main area (in window coordinates)
    /// starts after the rail and sidebar columns, ends inside the window and keeps its minimum. (The split view's
    /// detail wrapper spans the whole window under the sidebar column, so its frame says nothing.)
    private func splitFits(in window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let column = sidebarColumnWidth(in: window), let main = mainSplit(in: window) else {
            return false
        }
        let frame = main.convert(main.bounds, to: nil)
        return column >= CGFloat(Layout.sidebarMinWidth) - Self.tolerance
            && frame.minX >= railColumn + column - Self.tolerance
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
        let expandedMinimum = rail.rail.windowMinWidth(at: .medium)
        #expect(await Poll.until { window.contentLayoutRect.width >= expandedMinimum - Self.tolerance })
        #expect(await Poll.until { splitFits(in: window, railColumn: CGFloat(rail.rail.columnWidth(at: .medium))) }, """
        window \(window.contentLayoutRect.width), column \(String(describing: sidebarColumnWidth(in: window))), \
        main \(String(describing: mainSplit(in: window).map { $0.convert($0.bounds, to: nil) }))
        """)
        // At the expanded rail's minimum the sidebar gives way to its minimum so the terminal keeps its width (UX2-01);
        // the stored width is untouched.
        #expect(
            await waitForColumn(CGFloat(Layout.sidebarMinWidth), in: window),
            "expanded: \(String(describing: sidebarColumnWidth(in: window)))"
        )
        await workspace.layout.flushPendingSave()
        #expect(abs(workspace.layout.sidebarWidth - Layout.sidebarDefaultWidth) <= Self.tolerance)
        // With room for the stored width, a drag beyond it and the terminal's width, the sidebar is back and moves.
        let roomy = CGFloat(rail.rail.columnWidth(at: .medium) + Layout.sidebarDefaultWidth + Layout
            .mainAreaTerminalWidth)
            + Self.dividerMove + Self.tolerance
        window.setContentSize(NSSize(width: roomy, height: window.contentLayoutRect.height))
        #expect(await waitForColumn(CGFloat(Layout.sidebarDefaultWidth), in: window))
        #expect(await dividerMovesAreStored(in: window, workspace: workspace))
        rail.rail.setExpanded(false)
        #expect(await Poll.until { window.contentMinSize.width <= Layout.windowMinWidth.base + Self.tolerance })
        rail.stop()
        await project.close()
        window.close()
    }
}
