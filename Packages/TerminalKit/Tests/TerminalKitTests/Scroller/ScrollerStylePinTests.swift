import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// The test views' scroller style pin (step 41b, `ScrollerStylePin`): after the main run loop has run for longer
/// than AppKit needs to learn of an attached mouse (when System Settings "Show scroll bars" is "Automatically", the
/// real preference turns `.legacy` then), every factory's view still reads the pinned style, and a layer snapshot
/// with scrollback still equals the renderer's full redraw. Without the pin these fail on a machine with a mouse.
@MainActor
struct ScrollerStylePinTests {
    /// Longer than AppKit takes to re-read the preferred scroller style after launch (about a second, step 41b).
    static let runLoopSpin: TimeInterval = 2.5
    /// Enough output lines that a 6-row grid has scrollback.
    static let scrollbackLines = 30

    /// Runs the main run loop for `runLoopSpin` (bounded), as an async test that waits on the main actor does.
    static func spinMainRunLoop() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: runLoopSpin))
    }

    @Test func realCycleHostSnapshotHasNoScrollerAfterTheRunLoopRan() throws {
        let host = try RealCycleHost(columns: 20, rows: 6, scale: 2)
        defer { host.close() }
        host.feed(ScrollerTestSupport.lines(Self.scrollbackLines))
        #expect(try host.displayAndCompare() == 0)
        Self.spinMainRunLoop()
        host.feed(ScrollerTestSupport.lines(1, prefix: "after"))
        #expect(host.view.overlayScroller.preferredStyle() == ScrollerStylePin.style)
        #expect(host.view.overlayScroller.metrics.canScroll)
        #expect(!host.view.overlayScroller.isRevealed, "output does not reveal an overlay scroller")
        #expect(try host.displayAndCompare() == 0)
    }

    @Test func tabbedHostViewsReadThePinnedStyle() throws {
        let host = try TabbedRealCycleHost(tabs: 2, columns: 20, rows: 6, scale: 2)
        Self.spinMainRunLoop()
        for view in host.views {
            #expect(view.overlayScroller.preferredStyle() == ScrollerStylePin.style)
        }
    }

    @Test func swiftTermSessionViewReadsThePinnedStyle() throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm()
        defer { hosted.window.close() }
        Self.spinMainRunLoop()
        hosted.view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        #expect(hosted.view.overlayScroller.preferredStyle() == ScrollerStylePin.style)
        #expect(hosted.view.overlayScroller.metrics.canScroll)
        #expect(!hosted.view.overlayScroller.isRevealed, "output does not reveal an overlay scroller")
    }

    @Test func kiteSessionViewReadsThePinnedStyle() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        Self.spinMainRunLoop()
        #expect(session.gridView.overlayScroller.preferredStyle() == ScrollerStylePin.style)
    }
}
