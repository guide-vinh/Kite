import AppKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// M2, TE-PERF-02 (brief T17): `cat` of a generated 50 MB file in a real session (`TermPerfSessionHost`, 120 × 40),
/// then `echo` of a sentinel. Time from typing the command line to the first drawn frame whose rows show the
/// sentinel. Frames are taken at the main screen's refresh rate by `TermPerfFrameDriver` (the display link does not
/// tick offscreen); a 10 ms heartbeat on main records the largest gap. 3 runs, a fresh session each. The mixed
/// fixture is measured too, but a run over `mixedRunLimit` stops it (brief: mixed only if a run takes < 60 s).
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalCatPerformanceTests {
    static let columns = 120
    static let rows = 40
    static let plainRunLimit: Duration = .seconds(120)
    static let mixedRunLimit: Duration = .seconds(60)
    static let waitStep: Duration = .milliseconds(5)
    static let fileName = "kite-perf-cat.bin"
    static let markerPrefix = "kite-perf-"
    static let markerLength = 8

    @Test func catPlain() async throws {
        try await measure(.plain, limit: Self.plainRunLimit)
    }

    @Test func catMixed() async throws {
        try await measure(.mixed, limit: Self.mixedRunLimit)
    }

    private func measure(_ kind: TermPerfFixture.Kind, limit: Duration) async throws {
        let data = Data(TermPerfFixture.make(kind))
        let metric = "cat-\(kind.rawValue)"
        var times: [Double] = []
        var gaps: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            guard let result = try await Self.catOnce(data, limit: limit) else {
                TermPerfReport.notMeasured(metric, reason: "run \(run) took over \(limit)")
                return
            }
            TermPerfReport.run(metric, run: run, [
                ("seconds", result.seconds), ("main-max-gap-ms", result.gap),
                ("longest-frame-ms", result.longestFrame), ("frames", result.frames),
            ])
            times.append(result.seconds)
            gaps.append(result.gap)
        }
        let note = "\(data.count) bytes, \(Self.columns)x\(Self.rows), "
            + "frames at \(TermPerfFrameDriver.framesPerSecond) Hz"
        TermPerfReport.summary(metric, unit: "s", values: times, note: note)
        TermPerfReport.summary("\(metric)-main-max-gap", unit: "ms", values: gaps, note: "heartbeat every 10 ms")
    }

    private struct CatResult {
        var seconds: Double
        var gap: Double
        var longestFrame: Double
        var frames: Double
    }

    /// One run; nil when the sentinel was not drawn within `limit`.
    private static func catOnce(_ data: Data, limit: Duration) async throws -> CatResult? {
        let host = try TermPerfSessionHost(columns: columns, rows: rows)
        defer { host.close() }
        try data.write(to: host.directory.appending(path: fileName))
        try await host.start()
        let ready = try await TerminalTestSupport.waitUntil {
            host.presentFrame()
            return host.wakeCount > 0 && host.view.isDisplayLinkPaused
        }
        try #require(ready, "the shell's first output was drawn")
        let marker = markerPrefix + UUID().uuidString.prefix(markerLength)
        let driver = TermPerfFrameDriver(host: host) { host.rowsContain(marker) }
        let heartbeat = TermPerfHeartbeat()
        heartbeat.start()
        driver.start()
        defer {
            driver.stop()
            heartbeat.stop()
        }
        let clock = ContinuousClock()
        let start = clock.now
        // The typed line shows the quotes; only the command's output has the marker without them.
        let quoted = "\(markerPrefix)\"\(marker.dropFirst(markerPrefix.count))\""
        KiteSessionTestSupport.type("cat \(fileName); echo \(quoted)", into: host.session)
        while driver.matchedAt == nil, clock.now - start < limit {
            try await Task.sleep(for: waitStep)
        }
        guard let shownAt = driver.matchedAt else {
            return nil
        }
        return CatResult(
            seconds: TermPerfReport.seconds(shownAt - start),
            gap: TermPerfReport.milliseconds(heartbeat.largestGap),
            longestFrame: TermPerfReport.milliseconds(driver.longestTick),
            frames: Double(driver.framesDrawn)
        )
    }
}
