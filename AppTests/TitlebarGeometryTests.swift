import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Reading the traffic-light row from a window, the drag strip, and the chrome applied through SwiftUI.
@MainActor
struct TitlebarGeometryTests {
    private func makeWindow(fullSize: Bool) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        if fullSize {
            style.insert(.fullSizeContentView)
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base),
            styleMask: style,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        return window
    }

    @Test func noGeometryWithoutContentUnderTheTitleBar() {
        #expect(TitlebarGeometry(window: makeWindow(fullSize: false)) == nil)
    }

    @Test func compactToolbarRowIsTallerThanThePlainTitleBar() throws {
        let plain = try #require(TitlebarGeometry(window: makeWindow(fullSize: true)))
        let window = makeWindow(fullSize: true)
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unifiedCompact
        let compact = try #require(TitlebarGeometry(window: window))
        #expect(compact.rowHeight > plain.rowHeight)
        #expect(compact.leadingInset > 0)
    }

    @Test func nameGapIsAddedAfterTheZoomButton() throws {
        let window = makeWindow(fullSize: true)
        let narrow = try #require(TitlebarGeometry(window: window, nameGap: 0))
        let wide = try #require(TitlebarGeometry(window: window, nameGap: Layout.titlebarNameGap))
        #expect(wide.leadingInset - narrow.leadingInset == Layout.titlebarNameGap)
    }

    @Test func measuredDefaultUsesTheLayoutConstants() {
        #expect(TitlebarGeometry.measuredDefault.rowHeight == Layout.titlebarRowHeight)
        #expect(
            TitlebarGeometry.measuredDefault.leadingInset
                == Layout.trafficLightsTrailingEdge + Layout.titlebarNameGap
        )
    }

    @Test func dragViewMovesTheWindowAndPlainViewsDoNot() {
        #expect(WindowDragView().mouseDownCanMoveWindow)
        let window = makeWindow(fullSize: false)
        let strip = NSHostingView(rootView: WindowDragStrip())
        window.contentView = strip
        window.layoutIfNeeded()
        #expect(strip.firstDescendant(of: WindowDragView.self)?.mouseDownCanMoveWindow == true)
    }

    /// Content in the traffic-light row (the sidebar's top row, the drag strip) gets the clicks: the toolbar does not
    /// cover it.
    @Test func contentInTheTrafficLightRowReceivesClicks() async throws {
        let content = VStack(spacing: 0) {
            WindowDragStrip().frame(height: Layout.titlebarRowHeight)
            Spacer()
        }
        .ignoresSafeArea()
        .windowChrome(.workspace, title: "KiteProject")
        let window = HostingWindowFactory.makeWindow(
            with: content,
            size: NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        )
        defer { window.close() }
        let frameView = try #require(window.contentView?.superview)
        let contentView = try #require(window.contentView)
        // Middle of the row, right of the traffic lights (window coordinates, origin bottom-left).
        let point = NSPoint(x: frameView.bounds.midX, y: frameView.bounds.maxY - Layout.titlebarRowHeight / 2)
        #expect(await Poll.until { frameView.hitTest(point) is WindowDragView })
        #expect(frameView.hitTest(point)?.isDescendant(of: contentView) == true)
    }

    /// SwiftUI's toolbar bridging (e.g. hiding the toolbar on Welcome) must not bring the title band back once the
    /// window has settled (it did: Welcome showed the title until the chrome was re-applied on update/layout).
    @Test(arguments: [WindowChrome.welcome, .workspace])
    func titleStaysHiddenAfterSwiftUISettles(chrome: WindowChrome) async throws {
        let content = Color.clear.windowChrome(chrome, title: "KiteProject")
        let window = HostingWindowFactory.makeWindow(
            with: content,
            size: NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(window.titleVisibility == .hidden)
        #expect(window.titlebarAppearsTransparent)
        #expect(window.styleMask.contains(.fullSizeContentView))
        #expect((window.toolbar?.isVisible ?? false) == (chrome == .workspace))
    }

    @Test func swiftUIChromeKeepsTheProjectNameAsTheHiddenWindowTitle() async {
        let content = Color.clear.windowChrome(.workspace, title: "KiteProject")
        let window = HostingWindowFactory.makeWindow(
            with: content,
            size: NSSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        )
        defer { window.close() }
        #expect(await Poll.until { window.title == "KiteProject" })
        #expect(window.titleVisibility == .hidden)
        #expect(window.titlebarAppearsTransparent)
        #expect(window.styleMask.contains(.fullSizeContentView))
        #expect(window.toolbarStyle == .unifiedCompact)
        #expect(window.subtitle.isEmpty) // No navigation subtitle any more.
    }
}

private extension NSView {
    func firstDescendant<T: NSView>(of type: T.Type) -> T? {
        for subview in subviews {
            if let match = subview as? T ?? subview.firstDescendant(of: type) {
                return match
            }
        }
        return nil
    }
}
