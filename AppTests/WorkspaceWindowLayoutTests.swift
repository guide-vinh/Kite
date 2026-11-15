import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The workspace in a real window: the sidebar column runs the full window height (under the title bar), opens at
/// the stored width, stays within the `Layout` min/max, reports divider moves, and the main column sits to its
/// right, also from the top edge (no title band).
@MainActor
struct WorkspaceWindowLayoutTests {
    /// Allowed difference between a frame edge and the expected value (pixel rounding).
    private let tolerance: CGFloat = 1
    /// Offset from the default width, so the test cannot pass by accident with the default.
    private let storedOffset: Double = 60
    /// How far past a limit the divider is pushed.
    private let overshoot: Double = 100
    private let store = FakeSettingsStore()
    private let windowSize = NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)

    private var storedWidth: Double {
        Layout.sidebarDefaultWidth + storedOffset
    }

    private struct Harness {
        let window: NSWindow
        let layout: WorkspaceLayoutViewModel
        let sidebar: NSView
        let main: NSView
    }

    private func makeHarness() -> Harness {
        store.set(storedWidth, for: AppSettings.sidebarWidth)
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: .zero)
        store.removeAll() // So `hasValue(for:)` later reveals any write made by the split view.
        let sidebar = NSView()
        let main = NSView()
        let content = WorkspaceSplitView(
            layout: layout,
            toolWindows: ToolWindowsViewModel(store: FakeSettingsStore())
        ) {
            FrameProbe(view: sidebar).ignoresSafeArea()
        } main: {
            FrameProbe(view: main).ignoresSafeArea(edges: .top) // As `WorkspaceView` (drag strip at the top).
        } bottom: {
            Color.clear
        }
        .windowChrome(.workspace, title: "")
        let window = HostingWindowFactory.makeWindow(with: content, size: windowSize)
        return Harness(window: window, layout: layout, sidebar: sidebar, main: main)
    }

    private func frameInWindow(_ view: NSView) -> NSRect {
        view.convert(view.bounds, to: nil)
    }

    /// The vertical split view SwiftUI uses for the columns (the ancestor of the sidebar probe).
    private func columnSplitView(of view: NSView) -> NSSplitView? {
        var current = view.superview
        while let candidate = current {
            if let split = candidate as? NSSplitView, split.isVertical {
                return split
            }
            current = candidate.superview
        }
        return nil
    }

    private func waitForWidth(_ width: Double, of harness: Harness) async -> Bool {
        await Poll.until { abs(frameInWindow(harness.sidebar).width - CGFloat(width)) <= tolerance }
    }

    @Test func sidebarAndMainColumnsAreFullHeightAtTheStoredWidth() async {
        let harness = makeHarness()
        defer { harness.window.close() }
        let window = harness.window
        #expect(await waitForWidth(storedWidth, of: harness))
        let sidebarFrame = frameInWindow(harness.sidebar)
        #expect(abs(sidebarFrame.minY) <= tolerance)
        #expect(abs(sidebarFrame.maxY - window.frame.height) <= tolerance)
        let mainFrame = frameInWindow(harness.main)
        #expect(mainFrame.minX >= sidebarFrame.maxX)
        #expect(window.contentLayoutRect.maxY < window.frame.height)
        // Option A: no band above the main column; Floating Glass: only the panel's top gutter.
        #expect(abs(mainFrame.maxY - (window.frame.height - Layout.shellMainPanelInsets.top)) <= tolerance)
        #expect(harness.layout.sidebarWidth == storedWidth)
        await harness.layout.flushPendingSave()
        #expect(!store.hasValue(for: AppSettings.sidebarWidth))
    }

    @Test func dividerMoveIsReportedAndSaved() async {
        let harness = makeHarness()
        defer { harness.window.close() }
        #expect(await waitForWidth(storedWidth, of: harness))
        let split = columnSplitView(of: harness.sidebar)
        #expect(split != nil)
        let moved = storedWidth + storedOffset
        split?.setPosition(CGFloat(moved), ofDividerAt: 0)
        #expect(await waitForWidth(moved, of: harness))
        #expect(await Poll.until { abs(harness.layout.sidebarWidth - moved) <= Double(tolerance) })
        await harness.layout.flushPendingSave()
        #expect(abs(store.value(for: AppSettings.sidebarWidth) - moved) <= Double(tolerance))
    }

    @Test func dividerStaysWithinTheLimitsAndTheSidebarDoesNotCollapse() async {
        let harness = makeHarness()
        defer { harness.window.close() }
        #expect(await waitForWidth(storedWidth, of: harness))
        let split = columnSplitView(of: harness.sidebar)
        split?.setPosition(CGFloat(Layout.sidebarMinWidth), ofDividerAt: 0)
        #expect(await waitForWidth(Layout.sidebarMinWidth, of: harness))
        #expect(await Poll.until { harness.layout.sidebarWidth == Layout.sidebarMinWidth })
        // Pushing past the minimum neither narrows nor collapses the sidebar.
        split?.setPosition(CGFloat(Layout.sidebarMinWidth - overshoot), ofDividerAt: 0)
        #expect(await Poll.until { !harness.sidebar.isHiddenOrHasHiddenAncestor })
        #expect(await waitForWidth(Layout.sidebarMinWidth, of: harness))
        #expect(harness.layout.sidebarWidth == Layout.sidebarMinWidth)
        // The sidebar reaches its maximum only where the main area keeps its terminal width (UX2-01).
        let roomy = Layout.sidebarMaxWidth + Layout.mainAreaTerminalWidth + overshoot
        harness.window.setContentSize(NSSize(width: CGFloat(roomy), height: windowSize.height))
        split?.setPosition(CGFloat(Layout.sidebarMaxWidth + overshoot), ofDividerAt: 0)
        #expect(await waitForWidth(Layout.sidebarMaxWidth, of: harness))
        #expect(await Poll.until { harness.layout.sidebarWidth == Layout.sidebarMaxWidth })
    }
}
