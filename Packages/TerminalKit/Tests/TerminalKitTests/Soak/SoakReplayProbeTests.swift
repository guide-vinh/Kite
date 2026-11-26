import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// G10 follow-up: replays one soak stream at full speed into one session (`TermPerfSessionHost`), on the main actor,
/// one frame taken and drawn after every chunk, until `KITE_SOAK_PROBE=<fixture>:<mebibytes>` of it were fed. A stall
/// that comes from the stream's content then shows again at the same chunk; one that came from the machine does not.
/// Prints the slowest frames (`KITE-SOAK probe-frame`) and the footprint at every 10 % of the run. Opt-in like the
/// soak (`SoakConfiguration`), never part of `make test`.
@MainActor
@Suite(.serialized, .enabled(if: SoakProbeTarget.current != nil, SoakProbeTarget.disabledComment))
struct SoakReplayProbeTests {
    static let slowestKept = 10
    static let progressSteps = 10

    @Test func replay() throws {
        let target = try #require(SoakProbeTarget.current)
        let host = try TermPerfSessionHost(columns: SoakConfiguration.columns, rows: SoakConfiguration.rows)
        defer { host.close() }
        var fixture = SoakFixture(target.kind)
        let clock = ContinuousClock()
        var slowest: [(chunk: Int, fed: Int, time: Duration)] = []
        var fed = 0, chunk = 0, nextReport = 0
        let started = clock.now
        while fed < target.bytes {
            let bytes = fixture.next().bytes
            bytes.withUnsafeBytes { host.session.pump.deliver($0) }
            fed += bytes.count
            chunk += 1
            let start = clock.now
            // The wake that unpauses the display link needs a main-actor turn this loop never gives: take the frame
            // and draw what it invalidated directly, as `presentFrame` does once woken.
            autoreleasepool {
                host.view.renderNextFrame()
                host.draw(host.view.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) })
            }
            slowest.append((chunk, fed, clock.now - start))
            slowest.sort { $0.time > $1.time }
            slowest = Array(slowest.prefix(Self.slowestKept))
            if fed >= nextReport {
                SoakReport.line("probe-progress", [
                    ("fixture", target.kind.rawValue), ("chunk", "\(chunk)"),
                    ("fed-mib", SoakReport.format(Double(fed) / TermPerfReport.bytesPerMebibyte)),
                    ("footprint-mib", SoakReport.format(
                        Double(TermPerfFootprint.bytes() ?? 0) / TermPerfReport.bytesPerMebibyte
                    )),
                    ("seconds", SoakReport.format(TermPerfReport.seconds(clock.now - started))),
                ])
                nextReport += target.bytes / Self.progressSteps
            }
        }
        for (rank, frame) in slowest.enumerated() {
            SoakReport.line("probe-frame", [
                ("rank", "\(rank + 1)"), ("chunk", "\(frame.chunk)"),
                ("fed-mib", SoakReport.format(Double(frame.fed) / TermPerfReport.bytesPerMebibyte)),
                ("ms", SoakReport.format(TermPerfReport.milliseconds(frame.time))),
            ])
        }
        #expect(chunk > 0)
    }
}
