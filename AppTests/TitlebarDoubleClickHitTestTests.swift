import AppKit
@testable import Kite
import SwiftUI
import Testing

/// TITLEZOOM: the monitor tells empty space from controls by the window's own hit test. A SwiftUI control in front of
/// a window-drag view answers as its hosting view (not empty), the space beside it as the drag view (empty), a traffic
/// light as a control; SwiftUI's accessibility hit test cannot tell them apart without an assistive app.
@MainActor
struct TitlebarDoubleClickHitTestTests {
    private static let rowWidth: CGFloat = 400
    private static let rowHeight: CGFloat = 40
    private static let itemWidth: CGFloat = 100

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.rowWidth, height: Self.rowHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ZStack {
            WindowDragStrip()
            HStack(spacing: 0) {
                Button("Tab") {}.frame(width: Self.itemWidth)
                Text("Pill").onTapGesture(count: 2) {}.frame(width: Self.itemWidth)
                Color.clear
            }
            .padding(.leading, Self.itemWidth)
        }.frame(width: Self.rowWidth, height: Self.rowHeight))
        window.layoutIfNeeded()
        return window
    }

    private func isEmpty(atX x: CGFloat, in window: NSWindow) -> Bool {
        let hit = TitlebarDoubleClickMonitor.hit(at: NSPoint(x: x, y: Self.rowHeight / 2), in: window)
        return TitlebarDoubleClickTarget.isEmpty(hit)
    }

    @Test
    func swiftUIControlsKeepTheirClicksAndTheSpaceBesideThemIsEmpty() {
        let window = makeWindow()
        defer { window.close() }
        #expect(!isEmpty(atX: Self.itemWidth * 1.5, in: window)) // The button.
        #expect(!isEmpty(atX: Self.itemWidth * 2.5, in: window)) // The tap-gesture pill.
        #expect(isEmpty(atX: Self.rowWidth - Self.itemWidth / 2, in: window))
    }

    @Test
    func aTrafficLightKeepsItsClick() throws {
        let window = makeWindow()
        defer { window.close() }
        let close = try #require(window.standardWindowButton(.closeButton))
        let frame = close.convert(close.bounds, to: nil)
        let hit = TitlebarDoubleClickMonitor.hit(at: NSPoint(x: frame.midX, y: frame.midY), in: window)
        #expect(hit.isInControl)
        #expect(!TitlebarDoubleClickTarget.isEmpty(hit))
    }
}
