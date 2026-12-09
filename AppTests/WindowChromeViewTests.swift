import AppKit
@testable import Kite
import Testing

/// Option A chrome on a real `NSWindow`: no title band in either look (hidden, transparent title, full-size
/// content); the workspace keeps an empty `.unifiedCompact` toolbar for the traffic lights; `window.title` is kept.
@MainActor
struct WindowChromeViewTests {
    private let title = "KiteProject"

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.title = title
        return window
    }

    private func attach(_ chrome: WindowChrome, to window: NSWindow) -> WindowChromeView {
        let view = WindowChromeView()
        view.chrome = chrome
        window.contentView?.addSubview(view)
        return view
    }

    private func expectNoTitleBand(_ window: NSWindow) {
        #expect(window.titleVisibility == .hidden)
        #expect(window.titlebarAppearsTransparent)
        #expect(window.styleMask.contains(.fullSizeContentView))
        #expect(window.title == title) // Hidden, not removed: Window menu, Mission Control, VoiceOver.
    }

    @Test func workspaceHasNoTitleBandAndACompactToolbar() {
        let window = makeWindow()
        #expect(window.toolbar == nil)
        _ = attach(.workspace, to: window)
        expectNoTitleBand(window)
        #expect(window.toolbar != nil)
        #expect(window.toolbar?.items.isEmpty == true)
        #expect(window.toolbarStyle == .unifiedCompact)
    }

    @Test func workspaceKeepsAnExistingToolbar() {
        let window = makeWindow()
        let toolbar = NSToolbar()
        window.toolbar = toolbar
        _ = attach(.workspace, to: window)
        #expect(window.toolbar === toolbar)
        #expect(window.toolbarStyle == .unifiedCompact)
    }

    @Test func welcomeHasNoTitleBandAndAddsNoToolbar() {
        let window = makeWindow()
        let view = attach(.welcome, to: window)
        expectNoTitleBand(window)
        #expect(window.toolbar == nil)
        view.chrome = .workspace
        expectNoTitleBand(window)
        #expect(window.toolbarStyle == .unifiedCompact)
    }

    /// FIXBASICS (BASICS2 bug 7): Welcome keeps its close, minimise and zoom buttons.
    @Test func bothLooksShowTheWindowButtons() throws {
        for chrome in [WindowChrome.welcome, .workspace] {
            let window = makeWindow()
            let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
            let buttons = try kinds.map { try #require(window.standardWindowButton($0)) }
            buttons.forEach { $0.isHidden = true }
            _ = attach(chrome, to: window)
            #expect(buttons.allSatisfy { !$0.isHidden })
        }
    }

    @Test func chromeIsAppliedWhenTheViewJoinsAWindow() {
        let window = makeWindow()
        let view = WindowChromeView()
        view.chrome = .welcome
        #expect(window.titleVisibility == .visible)
        window.contentView?.addSubview(view)
        #expect(window.titleVisibility == .hidden)
    }

    @Test func reportsTheWindowsTrafficLightGeometry() throws {
        let window = makeWindow()
        let view = WindowChromeView()
        var reports: [TitlebarGeometry] = []
        view.onGeometryChange = { reports.append($0) }
        view.chrome = .workspace
        window.contentView?.addSubview(view)
        let geometry = try #require(reports.last)
        #expect(geometry == TitlebarGeometry(window: window))
        let reportCount = reports.count // Intermediate layout passes while the toolbar is set up may report too.
        view.reportGeometry()
        #expect(reports.count == reportCount) // Unchanged geometry is not reported again.
        let zoom = try #require(window.standardWindowButton(.zoomButton))
        let zoomFrame = zoom.convert(zoom.bounds, to: nil)
        let contentHeight = try #require(window.contentView).bounds.height
        #expect(geometry.leadingInset == zoomFrame.maxX + Layout.titlebarNameGap)
        #expect(geometry.rowHeight == contentHeight - window.contentLayoutRect.height)
        // The traffic lights lie inside the row.
        #expect(zoomFrame.minY >= contentHeight - geometry.rowHeight)
        #expect(zoomFrame.maxY <= contentHeight)
    }
}
