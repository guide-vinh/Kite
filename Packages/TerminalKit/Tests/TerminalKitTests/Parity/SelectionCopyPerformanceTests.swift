import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief KE-D item 4: what the selection screen copy (KE-A fix round 1: `takeFrame(withScreen:)` hands the view a
/// copy of the screen while it has a selection) costs. The parity classic stream (KE-B) into the Kite view
/// (`ParityKiteViewDriver`: real `TerminalEngine` + `TerminalGridView`, 120 × 40, 10 000 lines, offscreen draw) with
/// the selection of `ParitySelectionHold` (`none`, `live`, `transcript`). 3 runs; each run measures the three kinds
/// in turn, a fresh view each, after an unreported warm-up.
/// - `onMain`: per frame, on main, `feed` (`engine.feed(chunk)`) then `render` (`renderNextFrame()` + `draw(_:)`, the
///   selection check included), both thread CPU ms as KE-B.
/// - `onBackground`: `ParityBackgroundFeeder` feeds every frame back to back on its own thread while main takes
///   frames back to back (a stress shape: the app's display link takes at most one per refresh) until the feeder is
///   done. Feed: wall and feeding-thread CPU per call; render: main CPU per frame that drew. A feed that has to
///   duplicate the screen storage because main still holds the copy (copy-on-write) shows as feed CPU above `none`'s.
/// Opt-in (`KITE_PERF_TESTS=1`), numbers only, no budget asserted.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct SelectionCopyPerformanceTests {
    static let warmUpFrames = 200

    @Test func feedOnMain() throws {
        let stream = ParityStream.stream(.classic)
        try Self.warmUp(stream)
        for run in 1 ... TermPerfReport.runs {
            for kind in ParitySelectionHold.Kind.allCases {
                let driver = try ParityKiteViewDriver()
                var hold = ParitySelectionHold(kind)
                var times = ParityFrameTimes(feedRunsOnMain: true)
                for (index, frame) in stream.frames.enumerated() {
                    if index > 0 {
                        hold.ensure(on: driver.agent.gridView, engine: driver.agent.engine)
                    }
                    let (feed, render) = driver.frame(frame)
                    times.append(feed: feed, render: render)
                    hold.noteFrame(on: driver.agent.gridView)
                }
                TermPerfReport.run("selection-copy-main-\(kind.rawValue)", run: run, times.fields + Self.fields(hold))
            }
        }
    }

    @Test func feedOnBackground() throws {
        let stream = ParityStream.stream(.classic)
        try Self.warmUp(stream)
        for run in 1 ... TermPerfReport.runs {
            for kind in ParitySelectionHold.Kind.allCases {
                try Self.background(stream, kind: kind, run: run)
            }
        }
    }

    private static func background(_ stream: ParityStream, kind: ParitySelectionHold.Kind, run: Int) throws {
        let driver = try ParityKiteViewDriver()
        driver.agent.engine.feed(stream.frames[0])
        _ = driver.frame([])
        var hold = ParitySelectionHold(kind)
        let feeder = ParityBackgroundFeeder(engine: driver.agent.engine, frames: Array(stream.frames.dropFirst()))
        var renders: [Double] = []
        var loops = 0
        feeder.start()
        while !feeder.isDone {
            loops += 1
            hold.ensure(on: driver.agent.gridView, engine: driver.agent.engine)
            let drawn = driver.drawnFrames
            let (_, render) = driver.frame([])
            if driver.drawnFrames > drawn {
                renders.append(render)
                hold.noteFrame(on: driver.agent.gridView)
            }
        }
        _ = driver.frame([])
        let times = feeder.times
        TermPerfReport.run("selection-copy-background-\(kind.rawValue)", run: run, [
            ("feed-wall-median-ms", TermPerfReport.median(times.wall)),
            ("feed-wall-p99-ms", TermPerfReport.p99(times.wall)),
            ("feed-wall-max-ms", times.wall.max() ?? 0), ("feed-wall-total-s", Self.seconds(times.wall)),
            ("feed-cpu-median-ms", TermPerfReport.median(times.cpu)),
            ("feed-cpu-p99-ms", TermPerfReport.p99(times.cpu)),
            ("feed-cpu-max-ms", times.cpu.max() ?? 0), ("feed-cpu-total-s", Self.seconds(times.cpu)),
            ("render-median-ms", TermPerfReport.median(renders)), ("render-p99-ms", TermPerfReport.p99(renders)),
            ("render-max-ms", renders.max() ?? 0), ("render-total-s", Self.seconds(renders)),
            ("feeds", Double(times.wall.count)), ("drawn-frames", Double(renders.count)), ("loops", Double(loops)),
        ] + Self.fields(hold))
    }

    private static func fields(_ hold: ParitySelectionHold) -> [(String, Double)] {
        [
            ("selections", Double(hold.selections)), ("frames-with-selection", Double(hold.framesWithSelection)),
            ("load", ParityLoadAverage.oneMinute()),
        ]
    }

    private static func seconds(_ milliseconds: [Double]) -> Double {
        milliseconds.reduce(0, +) / ParityFrameTimes.millisecondsPerSecond
    }

    private static func warmUp(_ stream: ParityStream) throws {
        let driver = try ParityKiteViewDriver()
        var hold = ParitySelectionHold(.transcript)
        for frame in stream.frames.prefix(warmUpFrames) {
            _ = driver.frame(frame)
            hold.ensure(on: driver.agent.gridView, engine: driver.agent.engine)
        }
    }
}
