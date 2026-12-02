import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Kite engine (brief 50-peer-x2b A4): an animated frame change on a real shell gives at most N window-size changes,
/// the shell ends with the final grid (`stty size`, read on the child side), and a pending trailing send is dropped
/// when the session closes. Each send of the throttle is one `PseudoTerminal.resize` (`TIOCSWINSZ`). The throttle
/// runs on a `ManualResizeClock`, so the tests make no wall-clock sleep on the main actor: in a full parallel run on
/// a slow machine each main-actor hop can wait seconds, and 30 frame sleeps alone outlasted the hang guard.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionResizeCoalescingTests {
    private static let sizeMarker = "kite-stty-size "

    private final class Sends {
        var grids: [TerminalResizeGrid] = []
    }

    /// Counts what the throttle sends, then applies it as the session does.
    private static func countSends(of session: KiteTerminalSession) -> Sends {
        let sends = Sends()
        let apply = session.resizeThrottle.send
        session.resizeThrottle.send = { grid in
            sends.grids.append(grid)
            apply?(grid)
        }
        return sends
    }

    /// A started shell session whose resize throttle runs on `clock`.
    private static func startedSession(in directory: URL, clock: ManualResizeClock) async throws
        -> KiteTerminalSession
    {
        var seams = KiteTerminalSeams.machineIndependent
        seams.resizeClock = clock.resizeClock
        let session = try KiteSessionTestSupport.shellSession(in: directory, seams: seams)
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)
        return session
    }

    /// The shell's own `stty size` ("rows columns"), sent back as the window title (OSC 2) behind a marker. The wait
    /// follows the title change itself (`ObservedChange`), not a wall-clock poll.
    private static func sttySize(of session: KiteTerminalSession) async -> String? {
        KiteSessionTestSupport.type(
            "printf '\\033]2;\(sizeMarker)%s\\007' \"$(stty size)\"", into: session
        )
        var reported: String?
        _ = await ObservedChange.wait {
            let title = session.title
            reported = title.hasPrefix(sizeMarker) ? String(title.dropFirst(sizeMarker.count)) : nil
            return reported != nil
        }
        return reported
    }

    @Test func anAnimatedFrameChangeGivesAFewSizesEndingWithTheFinalGrid() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let clock = ManualResizeClock()
        let session = try await Self.startedSession(in: directory, clock: clock)
        defer { session.terminate() }
        let sends = Self.countSends(of: session)

        let elapsed = ResizeAnimation.run(on: clock) { session.gridView.setFrameSize($0) }
        clock.advance(by: ResizeAnimation.trailingSettle)

        let final = session.engine.gridSize
        let finalGrid = TerminalResizeGrid(columns: final.columns, rows: final.rows)
        #expect(sends.grids.count <= ResizeAnimation.maximumSends(over: elapsed), "\(sends.grids.count) in \(elapsed)")
        #expect(sends.grids.last == finalGrid)
        #expect(!session.resizeThrottle.hasPendingSend)
        #expect(await Self.sttySize(of: session) == "\(final.rows) \(final.columns)")
    }

    @Test func terminateDropsThePendingTrailingSend() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let clock = ManualResizeClock()
        let session = try await Self.startedSession(in: directory, clock: clock)
        let sends = Self.countSends(of: session)
        let sizes = ResizeAnimation.sizes

        session.gridView.setFrameSize(sizes[0])
        session.gridView.setFrameSize(sizes[1])
        #expect(sends.grids.count == 1)
        #expect(session.resizeThrottle.hasPendingSend)
        session.terminate()
        clock.advance(by: ResizeAnimation.trailingSettle)
        #expect(sends.grids.count == 1)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
    }
}
