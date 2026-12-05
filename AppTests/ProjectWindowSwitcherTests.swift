import AppKit
@testable import Kite
import SwiftUI
import Testing

/// `AppKitProjectWindowSwitcher` over two real hosted windows: bring forward at the source's frame (deminiaturizing
/// first), unknown URLs, and Close Project going through the window's close guard.
@MainActor
struct ProjectWindowSwitcherTests {
    private static let source = URL(filePath: "/projects/source", directoryHint: .isDirectory)
    private static let target = URL(filePath: "/projects/target", directoryHint: .isDirectory)
    private static let size = NSSize(width: 400, height: 300)

    private func makeWindows() -> (switcher: AppKitProjectWindowSwitcher, source: NSWindow, target: NSWindow) {
        let switcher = AppKitProjectWindowSwitcher()
        let source = HostingWindowFactory.makeWindow(with: Color.clear, size: Self.size)
        let target = HostingWindowFactory.makeWindow(with: Color.clear, size: Self.size)
        source.setFrame(NSRect(x: 120, y: 140, width: 640, height: 480), display: false)
        target.setFrame(NSRect(x: 40, y: 60, width: 500, height: 360), display: false)
        switcher.register(source, for: Self.source)
        switcher.register(target, for: Self.target)
        return (switcher, source, target)
    }

    @Test func bringForwardMovesTheTargetToTheSourceFrameAndFront() async {
        let (switcher, source, target) = makeWindows()
        defer {
            source.close()
            target.close()
        }
        source.makeKeyAndOrderFront(nil)
        switcher.bringForward(Self.target, matchingFrameOf: Self.source)
        #expect(target.frame == source.frame)
        #expect(target.isVisible)
        #expect(await Poll.until { NSApp.orderedWindows.firstIndex(of: target) ?? .max
                < NSApp.orderedWindows.firstIndex(of: source) ?? .max
        })
        #expect(await Poll.until { target.isKeyWindow || !NSApp.isActive })
    }

    /// A miniaturized target is deminiaturized, then matched and brought forward. The target only reports itself
    /// miniaturized (`MiniaturizedStateWindow`): a real miniaturize animates through the Dock on the main screen.
    @Test func bringForwardDeminiaturizesTheTarget() {
        let switcher = AppKitProjectWindowSwitcher()
        let source = HostingWindowFactory.makeWindow(with: Color.clear, size: Self.size)
        let target = MiniaturizedStateWindow(frame: NSRect(x: 40, y: 60, width: 500, height: 360))
        defer {
            source.close()
            target.close()
        }
        source.setFrame(NSRect(x: 120, y: 140, width: 640, height: 480), display: false)
        switcher.register(source, for: Self.source)
        switcher.register(target, for: Self.target)
        source.orderFront(nil)
        target.reportsMiniaturized = true
        switcher.bringForward(Self.target, matchingFrameOf: Self.source)
        #expect(target.deminiaturizeCalls == 1)
        #expect(!target.isMiniaturized)
        #expect(target.isVisible)
        #expect(target.frame == source.frame)
    }

    @Test func unknownURLsDoNothing() {
        let (switcher, source, target) = makeWindows()
        defer {
            source.close()
            target.close()
        }
        let before = (source.frame, target.frame)
        let unknown = URL(filePath: "/projects/unknown", directoryHint: .isDirectory)
        switcher.bringForward(unknown, matchingFrameOf: Self.source)
        switcher.requestClose(unknown)
        #expect(source.frame == before.0 && target.frame == before.1)
        #expect(!target.isVisible) // Never ordered in.
        switcher.unregister(Self.target)
        switcher.bringForward(Self.target, matchingFrameOf: Self.source)
        #expect(!target.isVisible)
        #expect(switcher.window(for: Self.source) === source)
        #expect(switcher.window(for: Self.target) == nil)
    }

    /// An unknown source still brings the target forward, without touching its frame.
    @Test func unknownSourceKeepsTheTargetFrame() {
        let (switcher, source, target) = makeWindows()
        defer {
            source.close()
            target.close()
        }
        let size = target.frame.size
        switcher.bringForward(
            Self.target,
            matchingFrameOf: URL(filePath: "/projects/gone", directoryHint: .isDirectory)
        )
        // Ordering in may nudge the origin onto the screen (AppKit constrains it); the size is the target's own.
        #expect(target.frame.size == size)
        #expect(target.frame != source.frame)
        #expect(target.isVisible)
    }

    /// Close Project asks the window's close guard (as the close button does): a guard that refuses keeps the window.
    @Test func requestCloseGoesThroughTheCloseGuard() {
        let (switcher, source, target) = makeWindows()
        defer {
            source.close()
            target.close()
        }
        target.orderFront(nil)
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: target)
        defer { closeGuard.uninstall() }
        var asked = 0
        closeGuard.shouldClose = {
            asked += 1
            return false
        }
        switcher.requestClose(Self.target)
        #expect(asked == 1)
        #expect(target.isVisible)
        closeGuard.shouldClose = {
            asked += 1
            return true
        }
        switcher.requestClose(Self.target)
        #expect(asked == 2)
        #expect(!target.isVisible)
    }
}
