import AppKit
import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief KE-D item 3: find over a full 10 000-line scrollback on both engines, same content: the parity classic
/// stream (KE-B, 120 × 40) frame by frame until Kite's scrollback holds 10 000 lines; the same frames go to SwiftTerm.
/// Queries: a 5-letter word of the stream (`word`) and a 5-letter word that never occurs (`missing`), both with each
/// engine's default options (case folded). 3 runs each; every number is wall time on the main thread.
/// - Kite (`TerminalFindController`'s path): `engine.snapshot()` + `TerminalBufferReader` + `TerminalSearch.search`
///   (every match up to `cap`), on a headless `TerminalEngine` fed the same frames. In the app the search itself runs
///   off the main thread; only the snapshot is on main. `capped`: the app's `TerminalLimits.maxFindMatches`; `all`: no
///   cap.
/// - SwiftTerm (the real `KiteTerminalView` of `SwiftTermAgentEngine`, frames through `dataReceived`):
///   - `find-next`: what its find bar runs when the query is typed (`findNext`; `scrollToResult: false`, so no
///     scroll and no redraw), on a cold line cache (`clearSearch()` first, as every output invalidates the cache);
///   - `count`: `searchMatchSummary(_:limit:)` (SwiftTerm's every-match path, `findAll`), cold, with Kite's cap
///     (`capped`) and without (`all`); `count-warm`: the same call again at once (the line cache kept).
///   Both run on the main thread in the app.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct EngineFindPerformanceTests {
    static let word = "token"
    static let missing = "zqxjv"
    static let settle: Duration = .milliseconds(100)

    @Test func findInFullScrollbackBothEngines() async throws {
        let (kite, frames) = Self.kiteUntilFull()
        let swiftTerm = try SwiftTermAgentEngine(
            size: AgentEngineSize(
                columns: ParityStream.columns, rows: ParityStream.rows, scrollbackLines: ParityStream.scrollbackLines
            ),
            variant: .dark, fontName: AgentEngines.menloFontName
        )
        for frame in frames {
            autoreleasepool {
                swiftTerm.output(frame)
            }
        }
        try await Task.sleep(for: Self.settle)
        TermPerfReport.run("engine-find-fill", run: 1, [
            ("frames", Double(frames.count)), ("kite-scrollback-lines", Double(kite.scrollbackCount)),
            ("swiftterm-scrollback-lines", Double(swiftTerm.scrollbackRows.count)),
            ("screen-rows-equal", Double(Self.equalRows(kite, swiftTerm))),
        ])
        for (name, query) in [("word", Self.word), ("missing", Self.missing)] {
            Self.measureKite(kite, query: query, name: name)
            Self.measureSwiftTerm(swiftTerm.terminalView, query: query, name: name)
        }
    }

    /// The classic frames until the scrollback is full, fed to a headless engine as the PTY pump would.
    private static func kiteUntilFull() -> (TerminalEngine, [[UInt8]]) {
        let engine = TerminalEngine(
            columns: ParityStream.columns, rows: ParityStream.rows, scrollbackLines: ParityStream.scrollbackLines
        )
        var frames: [[UInt8]] = []
        for frame in ParityStream.stream(.classic).frames {
            engine.feed(frame)
            frames.append(frame)
            if engine.scrollbackCount >= ParityStream.scrollbackLines {
                break
            }
        }
        return (engine, frames)
    }

    private static func equalRows(_ kite: TerminalEngine, _ swiftTerm: SwiftTermAgentEngine) -> Int {
        let reader = kite.reader()
        let kiteRows = (0 ..< ParityStream.rows).map { row in
            AgentEngines.trimmed(reader.line(reader.screenFirstLine + row).map(Self.text(of:)) ?? "")
        }
        return zip(kiteRows, swiftTerm.screenRows).filter { $0 == $1 }.count
    }

    private static func text(of line: TerminalBufferLine) -> String {
        (0 ..< line.columns).map { column in
            line.width(at: column) == .wideTail ? "" : String(String.UnicodeScalarView(line.characters(at: column)))
        }.joined()
    }

    private static func measureKite(_ engine: TerminalEngine, query: String, name: String) {
        for (variant, cap) in [("capped", TerminalLimits.maxFindMatches), ("all", Int.max)] {
            var times: [Double] = []
            var matches = 0
            for run in 1 ... TermPerfReport.runs {
                var result = TerminalSearchResult.empty
                let elapsed = ContinuousClock().measure {
                    result = TerminalSearch.search(query: query, in: engine.reader(), cap: cap)
                }
                matches = result.matches.count
                times.append(TermPerfReport.milliseconds(elapsed))
                TermPerfReport.run("engine-find-kite-\(name)-\(variant)", run: run, [
                    ("ms", times[times.count - 1]), ("matches", Double(matches)),
                    ("truncated", result.isTruncated ? 1 : 0),
                ])
            }
            TermPerfReport.summary(
                "engine-find-kite-\(name)-\(variant)", unit: "ms", values: times, note: "\(matches) matches"
            )
        }
    }

    private static func measureSwiftTerm(_ view: KiteTerminalView, query: String, name: String) {
        let calls: [(String, () -> Int)] = [
            ("find-next", {
                view.clearSearch()
                return view.findNext(query, scrollToResult: false) ? 1 : 0
            }),
            ("count-capped", {
                view.clearSearch()
                return view.searchMatchSummary(query, limit: TerminalLimits.maxFindMatches).total
            }),
            ("count-warm", { view.searchMatchSummary(query, limit: TerminalLimits.maxFindMatches).total }),
            ("count-all", {
                view.clearSearch()
                return view.searchMatchSummary(query, limit: Int.max).total
            }),
        ]
        for (variant, call) in calls {
            var times: [Double] = []
            var matches = 0
            for run in 1 ... TermPerfReport.runs {
                let elapsed = ContinuousClock().measure {
                    matches = autoreleasepool { call() }
                }
                times.append(TermPerfReport.milliseconds(elapsed))
                TermPerfReport.run("engine-find-swiftterm-\(name)-\(variant)", run: run, [
                    ("ms", times[times.count - 1]), ("matches", Double(matches)),
                ])
            }
            TermPerfReport.summary(
                "engine-find-swiftterm-\(name)-\(variant)", unit: "ms", values: times, note: "\(matches) matches"
            )
        }
        view.clearSearch()
    }
}
