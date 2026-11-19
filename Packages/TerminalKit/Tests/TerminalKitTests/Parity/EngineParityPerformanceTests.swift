import AppKit
import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief KE-B: the same Claude Code-like byte stream (`ParityStream`, classic and fullscreen, ≥ 20 MB, 120 × 40,
/// 10 000 lines) into both engines, in the same process and run. Opt-in (`KITE_PERF_TESTS=1`, `make perf-terminal`),
/// numbers only (`KITE-TERM-PERF` lines), no budget asserted.
/// - core: the frames into TerminalCore's `TerminalEmulator` and SwiftTerm's headless `Terminal` (the T17 M1 method),
///   MB/s, 3 runs, a fresh terminal each;
/// - view + memory: the frames one by one into a real view of each engine (`ParityKiteViewDriver`,
///   `ParitySwiftTermViewDriver`), main-thread CPU per frame, and the `phys_footprint` growth from before the view
///   was made to after the stream, 3 runs, a fresh view each, every view kept until the test ends so a later run
///   cannot reuse a freed one's memory. After an unreported warm-up of `warmUpFrames` frames on each engine.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct EngineParityPerformanceTests {
    static let warmUpFrames = 200

    @Test func coreClassic() throws {
        try measureCore(.classic)
    }

    @Test func coreFullscreen() throws {
        try measureCore(.fullscreen)
    }

    @Test func viewClassic() async throws {
        try await measureViews(.classic)
    }

    @Test func viewFullscreen() async throws {
        try await measureViews(.fullscreen)
    }

    // MARK: Core

    private func measureCore(_ shape: ParityStream.Shape) throws {
        let stream = ParityStream.stream(shape)
        try #require(stream.frames.allSatisfy { $0.count <= PTYLimits.readChunk })
        Self.reportMix(stream)
        let megabytes = Double(stream.byteCount) / TermPerfReport.bytesPerMegabyte
        var kite: [Double] = []
        var swiftTerm: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let kiteRate = megabytes / TermPerfReport.seconds(Self.feedKite(stream.frames))
            TermPerfReport.run("parity-core-kite-\(shape.rawValue)", run: run, [("mbps", kiteRate)])
            kite.append(kiteRate)
            let swiftTermRate = megabytes / TermPerfReport.seconds(Self.feedSwiftTerm(stream.frames))
            TermPerfReport.run("parity-core-swiftterm-\(shape.rawValue)", run: run, [("mbps", swiftTermRate)])
            swiftTerm.append(swiftTermRate)
            #expect(kiteRate.isFinite && kiteRate > 0 && swiftTermRate.isFinite && swiftTermRate > 0)
        }
        let note = "\(stream.byteCount) bytes, \(stream.frames.count) frames as chunks, "
            + "\(ParityStream.columns)x\(ParityStream.rows), \(ParityStream.scrollbackLines) scrollback"
        TermPerfReport.summary("parity-core-kite-\(shape.rawValue)", unit: "MB/s", values: kite, note: note)
        TermPerfReport.summary("parity-core-swiftterm-\(shape.rawValue)", unit: "MB/s", values: swiftTerm, note: note)
    }

    private static func reportMix(_ stream: ParityStream) {
        let kinds = ParityByteKind.allCases.map { ($0.rawValue, Double(stream.counts[$0] ?? 0)) }
        TermPerfReport.run("parity-mix-\(stream.shape.rawValue)", run: 0, kinds + [
            ("bytes", Double(stream.byteCount)), ("frames", Double(stream.frames.count)),
            ("largest-frame", Double(stream.frames.map(\.count).max() ?? 0)),
        ])
    }

    private static func feedKite(_ chunks: [[UInt8]]) -> Duration {
        var emulator = TerminalEmulator(
            columns: ParityStream.columns, rows: ParityStream.rows, scrollbackLines: ParityStream.scrollbackLines
        )
        return ContinuousClock().measure {
            for chunk in chunks {
                emulator.feed(chunk)
            }
        }
    }

    private static func feedSwiftTerm(_ chunks: [[UInt8]]) -> Duration {
        let delegate = TermPerfSwiftTermDelegate()
        let options = SwiftTerm.TerminalOptions(
            cols: ParityStream.columns, rows: ParityStream.rows, scrollback: ParityStream.scrollbackLines
        )
        let terminal = SwiftTerm.Terminal(delegate: delegate, options: options)
        return ContinuousClock().measure {
            for chunk in chunks {
                terminal.feed(byteArray: chunk)
            }
        }
    }

    // MARK: Views

    private struct ViewRun {
        var times: ParityFrameTimes
        var footprintMiB: Double
        var wallSeconds: Double
    }

    private func measureViews(_ shape: ParityStream.Shape) async throws {
        let stream = ParityStream.stream(shape)
        let warmUp = Array(stream.frames.prefix(Self.warmUpFrames))
        try await Self.warmUp(warmUp)
        var kept: [AnyObject] = []
        var kiteRuns: [ViewRun] = []
        var swiftTermRuns: [ViewRun] = []
        for run in 1 ... TermPerfReport.runs {
            let (kite, kiteRun) = try Self.runKite(stream)
            kept.append(kite)
            let (swiftTerm, swiftTermRun) = try await Self.runSwiftTerm(stream)
            kept.append(swiftTerm)
            let waitBaseline = try await swiftTerm.waitBaseline()
            let equalRows = zip(kite.agent.screenRows, swiftTerm.agent.screenRows).filter { $0 == $1 }.count
            Self.report("parity-view-kite-\(shape.rawValue)", run: run, kiteRun, [
                ("drawn-frames", Double(kite.drawnFrames)),
                ("scrollback-engine-mib", Double(kite.scrollbackBytes) / TermPerfReport.bytesPerMebibyte),
                ("scrollback-lines", Double(kite.scrollbackLines)), ("screen-rows-equal", Double(equalRows)),
            ])
            Self.report("parity-view-swiftterm-\(shape.rawValue)", run: run, swiftTermRun, [
                ("drawn-frames", Double(swiftTerm.drawnFrames)), ("timed-out-frames", Double(swiftTerm.timedOutFrames)),
                ("wait-baseline-ms", waitBaseline),
                ("scrollback-lines", Double(swiftTerm.agent.scrollbackRows.count)),
            ])
            #expect(swiftTerm.timedOutFrames == 0)
            kiteRuns.append(kiteRun)
            swiftTermRuns.append(swiftTermRun)
        }
        Self.summarize("parity-view-kite-\(shape.rawValue)", kiteRuns, frames: stream.frames.count)
        Self.summarize("parity-view-swiftterm-\(shape.rawValue)", swiftTermRuns, frames: stream.frames.count)
        withExtendedLifetime(kept) {}
    }

    private static func warmUp(_ frames: [[UInt8]]) async throws {
        let kite = try ParityKiteViewDriver()
        let swiftTerm = try ParitySwiftTermViewDriver()
        for frame in frames {
            _ = kite.frame(frame)
            _ = try await swiftTerm.frame(frame)
        }
    }

    private static func runKite(_ stream: ParityStream) throws -> (ParityKiteViewDriver, ViewRun) {
        let before = try #require(TermPerfFootprint.bytes())
        let start = ContinuousClock.now
        let driver = try ParityKiteViewDriver()
        var times = ParityFrameTimes(feedRunsOnMain: false)
        for frame in stream.frames {
            let (feed, render) = driver.frame(frame)
            times.append(feed: feed, render: render)
        }
        let after = try #require(TermPerfFootprint.bytes())
        return (driver, ViewRun(
            times: times, footprintMiB: (Double(after) - Double(before)) / TermPerfReport.bytesPerMebibyte,
            wallSeconds: TermPerfReport.seconds(ContinuousClock.now - start)
        ))
    }

    private static func runSwiftTerm(_ stream: ParityStream) async throws -> (ParitySwiftTermViewDriver, ViewRun) {
        let before = try #require(TermPerfFootprint.bytes())
        let start = ContinuousClock.now
        let driver = try ParitySwiftTermViewDriver()
        var times = ParityFrameTimes(feedRunsOnMain: true)
        for frame in stream.frames {
            let (feed, render) = try await driver.frame(frame)
            times.append(feed: feed, render: render)
        }
        let after = try #require(TermPerfFootprint.bytes())
        return (driver, ViewRun(
            times: times, footprintMiB: (Double(after) - Double(before)) / TermPerfReport.bytesPerMebibyte,
            wallSeconds: TermPerfReport.seconds(ContinuousClock.now - start)
        ))
    }

    private static func report(_ metric: String, run: Int, _ viewRun: ViewRun, _ extra: [(String, Double)]) {
        TermPerfReport.run(metric, run: run, viewRun.times.fields + [
            ("footprint-delta-mib", viewRun.footprintMiB), ("wall-s", viewRun.wallSeconds),
        ] + extra)
    }

    private static func summarize(_ metric: String, _ runs: [ViewRun], frames: Int) {
        let note = "\(frames) frames, main-thread CPU per frame"
        for phase in ParityFrameTimes.Phase.allCases {
            let medians = runs.map { TermPerfReport.median($0.times.values(phase)) }
            let p99s = runs.map { TermPerfReport.p99($0.times.values(phase)) }
            let totals = runs.map { $0.times.values(phase).reduce(0, +) / ParityFrameTimes.millisecondsPerSecond }
            TermPerfReport.summary("\(metric)-\(phase.rawValue)-median", unit: "ms", values: medians, note: note)
            TermPerfReport.summary("\(metric)-\(phase.rawValue)-p99", unit: "ms", values: p99s, note: note)
            TermPerfReport.summary("\(metric)-\(phase.rawValue)-total", unit: "s", values: totals, note: note)
        }
        TermPerfReport.summary(
            "\(metric)-footprint-delta", unit: "MiB", values: runs.map(\.footprintMiB), note: "fresh view, kept alive"
        )
    }
}
