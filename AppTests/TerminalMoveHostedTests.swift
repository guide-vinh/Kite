import AppKit
@testable import Kite
import SwiftUI
import TerminalUI
import Testing

/// TERMTAB in a hosted window (BLANKTERM): a terminal moved to the editor area with ⌃⌘T and back again is shown in
/// the panel's container: in the window, not hidden, with a frame. The live check TT.move found it blank (no text
/// area) after the move back.
@MainActor
@Suite(.serialized)
struct TerminalMoveHostedTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let size = NSSize(width: 800, height: 600)

    /// The editor area over the panel: in one SwiftUI graph, or each pane in its own `NSHostingView` as the app does
    /// (`WorkspaceSplitView`), so the two panes update on their own.
    private func host(_ workspace: WorkspaceViewModel, split: Bool) -> NSWindow {
        let panel = TerminalPanelView(
            viewModel: workspace.terminal, imageViewer: workspace.imageViewer, chat: workspace.chat,
            drag: TabStripDragHandler(workspace: workspace)
        )
        guard split else {
            return HostingWindowFactory.makeWindow(
                with: VStack(spacing: 0) { WorkspaceMainView(viewModel: workspace); panel }, size: Self.size
            )
        }
        let content = WorkspaceSplitView(layout: workspace.layout, toolWindows: workspace.toolWindows) {
            Color.clear
        } main: {
            WorkspaceMainView(viewModel: workspace)
        } bottom: {
            panel
        }
        return HostingWindowFactory.makeWindow(with: content, size: Self.size)
    }

    /// Whether `view` is shown in `window`: in it, in a shown container, with a frame.
    private func isShown(_ view: NSView, in window: NSWindow) -> Bool {
        view.window === window && view.superview is TerminalHostContainerView && !view.isHiddenOrHasHiddenAncestor
            && view.frame.width > 0 && view.frame.height > 0
    }

    private func describe(_ view: NSView, upper: NSView?, in window: NSWindow) -> String {
        let container = view.superview as? TerminalHostContainerView
        return "superview \(String(describing: view.superview.map { type(of: $0) })) isUpper \(view.superview === upper) "
            + "inWindow \(view.window === window) hidden \(view.isHiddenOrHasHiddenAncestor) "
            + "containerHidden \(String(describing: container?.isHidden)) containerInWindow \(container?.window != nil) "
            + "upperInWindow \(upper?.window != nil) frame \(view.frame)"
    }

    @Test(arguments: [1, 2], [false, true])
    func aTerminalMovedUpAndBackIsShownInThePanel(tabs count: Int, split: Bool) async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        for _ in 1 ..< count {
            workspace.terminal.newTab()
        }
        let window = host(workspace, split: split)
        defer {
            window.close()
            workspace.close()
        }
        let tab = try #require(workspace.terminal.selectedTab)
        let view = try #require(tab.hostedView)
        #expect(await Poll.until { isShown(view, in: window) }, "shown in the panel at first")

        await workspace.toggleTerminalPlacement(tab.id)?.value
        #expect(await Poll.until { isShown(view, in: window) }, "shown in the editor area")
        let upper = view.superview

        await workspace.toggleTerminalPlacement(tab.id)?.value
        #expect(
            await Poll.until { isShown(view, in: window) && view.superview !== upper },
            "shown in the panel again: \(describe(view, upper: upper, in: window))"
        )
        #expect(tab.hostedView === view)
    }
}
