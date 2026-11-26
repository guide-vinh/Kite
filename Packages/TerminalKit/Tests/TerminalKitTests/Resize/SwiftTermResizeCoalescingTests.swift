import AppKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// SwiftTerm (brief 50-peer-x2b A4): an animated frame change on a real shell gives at most N window-size changes,
/// and the pty ends with the final grid and the pixels SwiftTerm derives for it (`TIOCGWINSZ` on the master equals
/// `getWindowSize()`); a pending trailing send is dropped when the session closes. Each send that reaches the view is
/// one `LocalProcessTerminalView.sizeChanged` → `TIOCSWINSZ`. The throttle runs on a `ManualResizeClock`, so the
/// tests make no wall-clock sleep on the main actor (see `KiteSessionResizeCoalescingTests`).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct SwiftTermResizeCoalescingTests {
    private static let frame = NSRect(x: 0, y: 0, width: 900, height: 420)

    private final class Sends {
        var grids: [TerminalResizeGrid] = []
    }

    private func startedSession(
        in directory: URL,
        clock: ManualResizeClock = ManualResizeClock()
    ) throws -> (SwiftTermSession, NSWindow) {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration, resizeClock: clock.resizeClock)
        _ = NSApplication.shared
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        try session.start()
        return (session, window)
    }

    /// Counts what the throttle sends on to the view, then sends it as the proxy does.
    private func countSends(of session: SwiftTermSession) -> Sends {
        let sends = Sends()
        let forward = session.delegateProxy.resizeThrottle.send
        session.delegateProxy.resizeThrottle.send = { grid in
            sends.grids.append(grid)
            forward?(grid)
        }
        return sends
    }

    private func ptyWindowSize(of session: SwiftTermSession) throws -> winsize {
        let master = try #require(session.terminalView.process?.childfd)
        var size = winsize()
        try #require(ioctl(master, TIOCGWINSZ, &size) == 0)
        return size
    }

    @Test func anAnimatedFrameChangeGivesAFewSizesEndingWithTheFinalGridAndItsPixels() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let clock = ManualResizeClock()
        let (session, window) = try startedSession(in: directory, clock: clock)
        defer {
            session.terminate()
            window.close()
        }
        let sends = countSends(of: session)

        let elapsed = ResizeAnimation.run(on: clock) { session.terminalView.setFrameSize($0) }
        clock.advance(by: ResizeAnimation.trailingSettle)

        let terminal = session.terminalView.getTerminal()
        let finalGrid = TerminalResizeGrid(columns: terminal.cols, rows: terminal.rows)
        #expect(sends.grids.count <= ResizeAnimation.maximumSends(over: elapsed), "\(sends.grids.count) in \(elapsed)")
        #expect(sends.grids.last == finalGrid)
        #expect(!session.delegateProxy.resizeThrottle.hasPendingSend)
        let held = try ptyWindowSize(of: session)
        let expected = session.terminalView.getWindowSize()
        #expect(Int(held.ws_col) == finalGrid.columns && Int(held.ws_row) == finalGrid.rows)
        #expect(held.ws_xpixel == expected.ws_xpixel && held.ws_ypixel == expected.ws_ypixel)
    }

    @Test func aLoneChangeReachesThePtyAtOnce() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, window) = try startedSession(in: directory)
        defer {
            session.terminate()
            window.close()
        }
        session.terminalView.setFrameSize(ResizeAnimation.sizes[0])
        let terminal = session.terminalView.getTerminal()
        let held = try ptyWindowSize(of: session)
        #expect(Int(held.ws_col) == terminal.cols && Int(held.ws_row) == terminal.rows)
    }

    /// A zoom right after a frame change (within the interval) still reaches the pty at once.
    @Test func aZoomRightAfterAFrameChangeReachesThePtyAtOnce() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, window) = try startedSession(in: directory)
        defer {
            session.terminate()
            window.close()
        }
        session.terminalView.setFrameSize(ResizeAnimation.sizes[0])
        session.apply(fontName: TerminalTestSupport.missingFontName, size: TerminalTestSupport.fontSize * 2)
        let terminal = session.terminalView.getTerminal()
        let held = try ptyWindowSize(of: session)
        #expect(Int(held.ws_col) == terminal.cols && Int(held.ws_row) == terminal.rows)
        #expect(!session.delegateProxy.resizeThrottle.hasPendingSend)
    }

    @Test func terminateDropsThePendingTrailingSend() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let clock = ManualResizeClock()
        let (session, window) = try startedSession(in: directory, clock: clock)
        defer { window.close() }
        let sends = countSends(of: session)
        let sizes = ResizeAnimation.sizes

        session.terminalView.setFrameSize(sizes[0])
        session.terminalView.setFrameSize(sizes[1])
        #expect(sends.grids.count == 1)
        #expect(session.delegateProxy.resizeThrottle.hasPendingSend)
        session.terminate()
        clock.advance(by: ResizeAnimation.trailingSettle)
        #expect(sends.grids.count == 1)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
    }
}
