import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Expanding / collapsing the rail in a live (hosted) project window (brief 28b fix rounds 1 and 2).
///
/// F3: the rail is its own shell column before the split view (`ProjectRailSidebar`), so the split view's sidebar
/// column keeps its stored width in both modes (where the window has the room for it and the terminal's width, UX2-01),
/// the stored width is unchanged, and a divider move afterwards is stored.
/// F1: expanding in a window at the minimum size widens the window to the expanded minimum, and the rail, the sidebar
/// and the main area all keep their minimums.
@MainActor
struct ProjectRailToggleLayoutTests {
    private nonisolated static let tolerance: CGFloat = 1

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

    /// Waits until the rail toggle has settled (RMSIDEBAR): the split view spans the window after `railColumn` and the
    /// sidebar is the stored width as `SidebarWidthRule` lays it out there, both held for `settleTime`. The animated
    /// toggle passes through the final widths only in passing, so a single match could be mid-animation.
    private func waitForSettledColumn(
        stored: Double, railColumn: Double, in window: NSWindow
    ) async -> Bool {
        var settledSince: ContinuousClock.Instant?
        return await Poll.until {
            guard let expected = settledColumnWidth(stored: stored, railColumn: railColumn, in: window) else {
                settledSince = nil
                return false
            }
            let now = ContinuousClock.now
            let since = settledSince ?? now
            settledSince = since
            return abs((sidebarColumnWidth(in: window) ?? 0) - expected) <= Self.tolerance
                && now - since >= Self.settleTime
        }
    }

    /// The sidebar column width `stored` lays out at, once the split view spans the window after `railColumn`; nil
    /// while it does not.
    private func settledColumnWidth(stored: Double, railColumn: Double, in window: NSWindow) -> CGFloat? {
        guard let split = columnSplit(in: window),
              abs(split.bounds.width - (window.contentLayoutRect.width - CGFloat(railColumn))) <= Self.tolerance
        else {
            return nil
        }
        let rule = SidebarWidthRule(
            minimum: CGFloat(Layout.sidebarMinWidth),
            maximum: CGFloat(Layout.sidebarMaxWidth),
            mainPreferred: CGFloat(Layout.mainAreaTerminalWidth)
        )
        return rule.width(stored: CGFloat(stored), available: split.bounds.width - split.dividerThickness)
    }

    /// How long a toggle's final layout must hold before it counts as settled.
    private static let settleTime: Duration = .milliseconds(150)
    /// The app's default window width: with the rail expanded the sidebar gives way to keep the terminal's width.
    nonisolated static let standardWidth = Layout.windowDefaultWidth
    /// A window with room for the expanded rail, the stored sidebar width and the terminal's width.
    nonisolated static let roomyWidth = Layout.projectRailExpandedWidth.base
        + CGFloat(Layout.sidebarDefaultWidth + Layout.mainAreaTerminalWidth) + dividerMove + tolerance

    /// Expanding and collapsing the rail never changes the stored width, and lays the sidebar out at it (given way
    /// to the terminal's width only where the window lacks the room, UX2-01), whether the toggle is animated or
    /// instant (Reduce Motion, injected so the machine's setting does not matter, CLAUDE.md §8; RMSIDEBAR).
    @Test(arguments: [false, true], [
        ProjectRailToggleLayoutTests.standardWidth, ProjectRailToggleLayoutTests.roomyWidth,
    ])
    func toggleKeepsTheStoredSidebarWidth(reduceMotion: Bool, windowWidth: CGFloat) async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\._accessibilityReduceMotion, reduceMotion)
        let size = NSSize(width: windowWidth, height: SnapshotRenderer.windowSize.height)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua, size: size)
        let stored = Layout.sidebarDefaultWidth
        for expanded in [false, true, false] {
            rail.rail.setExpanded(expanded)
            let railColumn = rail.rail.columnWidth(at: .medium)
            #expect(
                await waitForSettledColumn(stored: stored, railColumn: railColumn, in: window),
                "expanded \(expanded): \(String(describing: sidebarColumnWidth(in: window)))"
            )
            if windowWidth == Self.roomyWidth || !expanded {
                #expect(abs((sidebarColumnWidth(in: window) ?? 0) - CGFloat(stored)) <= Self.tolerance)
            }
            await workspace.layout.flushPendingSave()
            #expect(abs(workspace.layout.sidebarWidth - stored) <= Self.tolerance)
            #expect(project.fixture.store.value(for: AppSettings.sidebarWidth) == stored)
        }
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
    private nonisolated static let dividerMove: CGFloat = 20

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
