import AppKit
@testable import Kite
import Testing

/// With every tool window hidden the editor uses the whole window: no sidebar column, no divider, no bottom panel.
/// The editor's frame is the content area under the main column's top row (the tab strip, level with the traffic
/// lights) and the path bar, inside the main panel's shell gutters (Floating Glass: `Layout.panelGutter` on every
/// side, merge of step 25 into step 27). Showing the tool windows again gives them their room back.
@MainActor
struct ToolWindowsLayoutTests {
    /// Allowed difference between a frame edge and the expected value (pixel rounding).
    private static let tolerance: CGFloat = 1

    private func isClose(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) <= Self.tolerance
    }

    @Test func editorFillsTheContentAreaWithEveryToolWindowHidden() async throws {
        let harness = try await ToolWindowsWindow.make(sidebarVisible: false, terminalVisible: false)
        let gutter = Layout.panelGutter
        // Read when evaluated: the window takes its final size and title-bar row only once it has settled. The main
        // panel's top is its gutter, the tab band (the title-bar row) and the path bar (the active tab's breadcrumb).
        var expected: NSRect {
            let bounds = harness.contentBounds
            let top = gutter + harness.topRowHeight + Layout.breadcrumbHeight.base
            return NSRect(
                x: bounds.minX + gutter, y: bounds.minY + gutter,
                width: bounds.width - 2 * gutter, height: bounds.height - top - gutter
            )
        }
        let filled = await Poll.until {
            guard let frame = harness.editorFrame() else { return false }
            return isClose(frame.minX, expected.minX) && isClose(frame.maxX, expected.maxX)
                && isClose(frame.minY, expected.minY) && isClose(frame.maxY, expected.maxY)
        }
        let frame = try #require(harness.editorFrame(), "no editor on screen")
        #expect(filled, "editor \(frame), content area \(expected)")
        #expect(harness.topRowHeight > 0)
        await harness.close()
    }

    @Test func showingTheToolWindowsAgainShrinksTheEditor() async throws {
        let harness = try await ToolWindowsWindow.make(sidebarVisible: false, terminalVisible: false)
        let bounds = harness.contentBounds
        #expect(await Poll.until {
            harness.editorFrame().map { isClose($0.minX, bounds.minX + Layout.panelGutter) } ?? false
        })
        harness.workspace.toggleToolWindow(.files)
        harness.workspace.toggleToolWindow(.terminal)
        let shrunk = await Poll.until {
            guard let frame = harness.editorFrame() else { return false }
            return frame.minX >= bounds.minX + CGFloat(Layout.sidebarMinWidth)
                && frame.minY >= bounds.minY + CGFloat(Layout.bottomPanelMinHeight)
        }
        #expect(shrunk, "editor \(String(describing: harness.editorFrame()))")
        #expect(harness.workspace.toolWindows.isVisible(.files))
        #expect(harness.workspace.toolWindows.isVisible(.terminal))
        await harness.close()
    }

    /// Only the sidebar hidden: the editor spans the full width (inside the gutters) above the terminal; only the
    /// terminal hidden: it reaches the bottom gutter right of the sidebar.
    @Test func eachHiddenToolWindowGivesItsRoomToTheEditor() async throws {
        let noSidebar = try await ToolWindowsWindow.make(sidebarVisible: false, terminalVisible: true)
        let bounds = noSidebar.contentBounds
        #expect(await Poll.until {
            guard let frame = noSidebar.editorFrame() else { return false }
            return isClose(frame.minX, bounds.minX + Layout.panelGutter)
                && isClose(frame.maxX, bounds.maxX - Layout.panelGutter)
                && frame.minY >= bounds.minY + CGFloat(Layout.bottomPanelMinHeight)
        }, "no sidebar: \(String(describing: noSidebar.editorFrame()))")
        await noSidebar.close()

        let noTerminal = try await ToolWindowsWindow.make(sidebarVisible: true, terminalVisible: false)
        #expect(await Poll.until {
            guard let frame = noTerminal.editorFrame() else { return false }
            return isClose(frame.minY, bounds.minY + Layout.panelGutter)
                && frame.minX >= bounds.minX + CGFloat(Layout.sidebarMinWidth)
        }, "no terminal: \(String(describing: noTerminal.editorFrame()))")
        await noTerminal.close()
    }
}
