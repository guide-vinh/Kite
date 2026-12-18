import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief KE-D item 1: the memory one Kite terminal view takes for the parity stream (`ParityStream`, KE-B), alone in
/// the test process (KE-B's shared-process deltas were unreliable); run one test per `swift test` invocation (`--filter
/// EngineMemoryPerformanceTests/classic`) so each shape gets a fresh process too.
///
/// After an unreported warm-up of `warmUpFrames` frames on a throwaway view of the same engine (released and drained),
/// `phys_footprint` is read before the measured view is made, after the last frame, and after the view is released and
/// the main queue had `drainPause` to run what it still holds (one autorelease drain). The Kite driver draws into an
/// offscreen test canvas (KE-B): its size is measured on its own (a second canvas of the same size, filled), so the
/// view's own growth is the growth minus that. Brief KE-E adds the growth split by region (`stream-*`,
/// `TermPerfRegions`), what each view holds (`ParityMemoryProbe`), and after those reads the fairness probe (`cycle-*`:
/// the view moved into a window with a window-server window and taken through AppKit's display cycle). Opt-in
/// (`KITE_PERF_TESTS=1`), numbers only, no budget asserted.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct EngineMemoryPerformanceTests {
    static let warmUpFrames = 200
    static let drainPause: Duration = .milliseconds(200)

    @Test func classic() async throws {
        try await measure(.classic)
    }

    @Test func fullscreen() async throws {
        try await measure(.fullscreen)
    }

    private struct Run {
        var afterStream: UInt64
        var canvasBytes: UInt64
        var canvasComputedBytes: Int
        var scrollbackLines: Int
        /// Region split read right after `afterStream` (brief KE-E), and the engine's probe rows.
        var regions: TermPerfRegions?
        var probe: [(String, Double)]
    }

    private func measure(_ shape: ParityStream.Shape) async throws {
        let stream = ParityStream.stream(shape)
        let load = ParityLoadAverage.oneMinute()
        try Self.warmUp(Array(stream.frames.prefix(Self.warmUpFrames)))
        try await Self.drain()
        let before = try #require(TermPerfFootprint.bytes())
        let beforeRegions = try #require(TermPerfRegions.read())
        let run = try Self.runKite(stream, since: beforeRegions)
        try await Self.drain()
        let released = try #require(TermPerfFootprint.bytes())
        let growth = Self.mebibytes(Double(run.afterStream) - Double(before))
        let canvas = Self.mebibytes(Double(run.canvasBytes))
        TermPerfReport.run("parity-memory-kite-\(shape.rawValue)", run: 1, [
            ("before-mib", Self.mebibytes(Double(before))),
            ("after-stream-mib", Self.mebibytes(Double(run.afterStream))),
            ("after-release-mib", Self.mebibytes(Double(released))),
            ("growth-mib", growth), ("canvas-mib", canvas),
            ("canvas-computed-mib", Self.mebibytes(Double(run.canvasComputedBytes))),
            ("view-growth-mib", growth - canvas),
            ("retained-after-release-mib", Self.mebibytes(Double(released) - Double(before))),
            ("scrollback-lines", Double(run.scrollbackLines)), ("frames", Double(stream.frames.count)),
            ("load-before", load), ("load-after", ParityLoadAverage.oneMinute()),
        ] + (run.regions?.mebibytes(since: beforeRegions, prefix: "stream-") ?? []) + run.probe)
        #expect(run.afterStream > 0)
    }

    private static func mebibytes(_ bytes: Double) -> Double {
        bytes / TermPerfReport.bytesPerMebibyte
    }

    /// Lets the main queue run what it still holds (queued display updates), so its autorelease pool
    /// drains and released views are freed.
    private static func drain() async throws {
        autoreleasepool {}
        try await Task.sleep(for: drainPause)
    }

    private static func warmUp(_ frames: [[UInt8]]) throws {
        let driver = try ParityKiteViewDriver()
        for frame in frames {
            _ = driver.frame(frame)
        }
    }

    private static func runKite(_ stream: ParityStream, since start: TermPerfRegions) throws -> Run {
        var driver: ParityKiteViewDriver? = try ParityKiteViewDriver()
        for frame in stream.frames {
            _ = driver?.frame(frame)
        }
        let after = try #require(TermPerfFootprint.bytes())
        let regions = TermPerfRegions.read()
        let agent = try #require(driver?.agent)
        let probe = ParityMemoryProbe.kiteRows(agent)
        let lines = driver?.scrollbackLines ?? 0
        let canvas = try ParityCanvasCost.measure(size: agent.gridView.bounds.size, scale: KiteAgentEngine.scale)
        let cycle = ParityMemoryProbe.realCycleRows(agent.gridView, since: start, prefix: "cycle-")
        let layer = cycle.rows + ParityMemoryProbe.kiteRows(agent).map { ("cycle-\($0.0)", $0.1) }
        withExtendedLifetime(cycle.window) {}
        driver = nil
        return Run(
            afterStream: after, canvasBytes: canvas.footprintBytes, canvasComputedBytes: canvas.pixelBytes,
            scrollbackLines: lines, regions: regions, probe: probe + layer
        )
    }
}
