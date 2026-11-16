import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Kite engine (brief 50-peer-x2b A4): an animated frame change on a real shell gives at most N window-size changes,
/// the shell ends with the final grid (`stty size`, read on the child side), and a pending trailing send is dropped
/// when the session closes. Each send of the throttle is one `PseudoTerminal.resize` (`TIOCSWINSZ`).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionResizeCoalescingTests {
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

    /// Runs `stty size` into a fresh file and returns what it printed ("rows columns").
    private static func sttySize(of session: KiteTerminalSession, in directory: URL) async throws -> String {
        let file = directory.appending(path: "size-\(UUID().uuidString)")
        let path = try TerminalTestSupport.physicalPath(of: directory) + "/" + file.lastPathComponent
        KiteSessionTestSupport.type("stty size > '\(path).tmp' && mv '\(path).tmp' '\(path)'", into: session)
        let written = try await TerminalTestSupport.waitUntil {
            FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        }
        try #require(written)
        return try String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @Test func anAnimatedFrameChangeGivesAFewSizesEndingWithTheFinalGrid() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)
        let sends = Self.countSends(of: session)

        let elapsed = try await ResizeAnimation.run { session.gridView.setFrameSize($0) }
        try await Task.sleep(for: ResizeAnimation.trailingSettle)

        let final = session.engine.gridSize
        let finalGrid = TerminalResizeGrid(columns: final.columns, rows: final.rows)
        #expect(sends.grids.count <= ResizeAnimation.maximumSends(over: elapsed), "\(sends.grids.count) in \(elapsed)")
        #expect(sends.grids.last == finalGrid)
        #expect(try await Self.sttySize(of: session, in: directory) == "\(final.rows) \(final.columns)")
    }

    @Test func terminateDropsThePendingTrailingSend() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)
        let sends = Self.countSends(of: session)
        let sizes = ResizeAnimation.sizes

        session.gridView.setFrameSize(sizes[0])
        session.gridView.setFrameSize(sizes[1])
        #expect(sends.grids.count == 1)
        #expect(session.resizeThrottle.hasPendingSend)
        session.terminate()
        try await Task.sleep(for: ResizeAnimation.trailingSettle)
        #expect(sends.grids.count == 1)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
    }
}
