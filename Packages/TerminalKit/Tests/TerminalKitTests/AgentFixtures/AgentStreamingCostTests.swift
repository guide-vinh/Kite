import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X1b, A9: main-thread cost of one streaming frame on each engine, for the fixed Claude-style spinner run
/// (`ClaudeStyleFixture.frameCount` frames, 80 × 24) and the fixed Codex-style history run
/// (`CodexStyleFixture.insertionCount` insertions): the chunk fed through the engine's real output path (SwiftTerm:
/// `dataReceived` with the kitty keyboard filter) plus the drawing (`AgentFrameDrawer`). `streamingRuns` runs on a
/// fresh engine each; median and 95th percentile per run and over all runs (`KITE-AGENT streaming` lines). The
/// 95th percentile over all runs must stay within `AgentFixtureLimits.maxStreamingFrameMilliseconds`.
/// Serialized so no two timed loops share the main actor's turns. Opt-in like the other timing suites
/// (`KITE_PERF_TESTS=1`, `make perf-terminal`): in the full parallel `swift test` run it made the real-shell foreground
/// checks (`ForegroundActivityTests`) miss their `sleep` (report x1b).
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct AgentStreamingCostTests {
    enum Run: String, CaseIterable, Sendable {
        case claudeFrame = "claude-frame"
        case codexInsertion = "codex-insertion"

        var chunks: [[UInt8]] {
            switch self {
            case .claudeFrame: ClaudeStyleFixture.chunks()
            case .codexInsertion: CodexStyleFixture.chunks()
            }
        }
    }

    private nonisolated static let pairs = AgentEngineKind.allCases.flatMap { kind in Run.allCases.map { (kind, $0) } }
    private static let percentile95 = 0.95
    /// Repetitions of the filter over the whole run, so its cost per frame rises above the clock's resolution.
    private static let filterRepetitions = 100

    static func percentile(_ values: [Double], _ fraction: Double) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else {
            return 0
        }
        let rank = Int((Double(sorted.count) * fraction).rounded(.up))
        return sorted[min(max(rank - 1, 0), sorted.count - 1)]
    }

    /// One timed run: milliseconds per frame after the warm-up.
    private static func timedRun(_ kind: AgentEngineKind, _ run: Run, full: Bool) throws -> [Double] {
        let engine = try AgentEngines.make(kind)
        let drawer = try AgentFrameDrawer(engine)
        let clock = ContinuousClock()
        var times: [Double] = []
        for (index, chunk) in run.chunks.enumerated() {
            let start = clock.now
            engine.output(chunk)
            drawer.draw(full: full)
            if index >= AgentFixtureLimits.warmUpFrames {
                times.append(TermPerfReport.milliseconds(clock.now - start))
            }
        }
        return times
    }

    private static func measure(_ kind: AgentEngineKind, _ run: Run, full: Bool) async throws -> Double {
        var all: [Double] = []
        var runP95: [Double] = []
        let metric = run.rawValue + (full ? "-full" : "")
        for index in 1 ... AgentFixtureLimits.streamingRuns {
            let times = try timedRun(kind, run, full: full)
            all += times
            runP95.append(percentile(times, percentile95))
            AgentReport.line("streaming", ["engine": kind.rawValue, "run": metric, "pass": "\(index)"], [
                "median-ms": percentile(times, 0.5), "p95-ms": percentile(times, percentile95),
                "max-ms": times.max() ?? 0, "frames": Double(times.count),
            ])
        }
        let p95 = percentile(all, percentile95)
        AgentReport.line("streaming", ["engine": kind.rawValue, "run": metric, "pass": "all"], [
            "median-ms": percentile(all, 0.5), "p95-ms": p95,
            "p95-spread-ms": (runP95.max() ?? 0) - (runP95.min() ?? 0),
        ])
        return p95
    }

    @Test(arguments: pairs)
    func streamingFrameStaysWithinTheBudget(kind: AgentEngineKind, run: Run) async throws {
        let p95 = try await Self.measure(kind, run, full: false)
        #expect(p95 <= AgentFixtureLimits.maxStreamingFrameMilliseconds, "\(kind) \(run.rawValue): p95 \(p95) ms")
        if kind == .kite {
            _ = try await Self.measure(kind, run, full: true) // The whole view, to compare with SwiftTerm's number.
        }
    }

    /// The kitty keyboard filter's share of a SwiftTerm frame (it runs on every chunk of output, x1a2).
    @Test(arguments: Run.allCases)
    func kittyKeyboardFilterCostPerFrame(run: Run) {
        let chunks = run.chunks
        let clock = ContinuousClock()
        let start = clock.now
        var passed = 0
        for _ in 0 ..< Self.filterRepetitions {
            var filter = TerminalKittyKeyboardFilter()
            for chunk in chunks {
                passed += filter.filter(chunk[...]).count
            }
        }
        let perFrame = TermPerfReport.milliseconds(clock.now - start) / Double(Self.filterRepetitions * chunks.count)
        let bytes = Double(chunks.map(\.count).reduce(0, +)) / Double(chunks.count)
        AgentReport.line("kitty-filter", ["run": run.rawValue], ["ms-per-frame": perFrame, "bytes-per-frame": bytes])
        #expect(passed == Self.filterRepetitions * chunks.map(\.count).reduce(0, +), "the fixtures hold no kitty keys")
    }

    /// The OSC 9 / 777 filter's share of a SwiftTerm frame (it runs on every chunk after the kitty filter, f1).
    @Test(arguments: Run.allCases)
    func agentOSCFilterCostPerFrame(run: Run) {
        let chunks = run.chunks
        let clock = ContinuousClock()
        let start = clock.now
        var passed = 0
        for _ in 0 ..< Self.filterRepetitions {
            var filter = TerminalAgentOSCFilter()
            for chunk in chunks {
                passed += filter.filter(chunk[...]).output.count
            }
        }
        let perFrame = TermPerfReport.milliseconds(clock.now - start) / Double(Self.filterRepetitions * chunks.count)
        let bytes = Double(chunks.map(\.count).reduce(0, +)) / Double(chunks.count)
        AgentReport.line(
            "agent-osc-filter",
            ["run": run.rawValue],
            ["ms-per-frame": perFrame, "bytes-per-frame": bytes]
        )
        #expect(passed == Self.filterRepetitions * chunks.map(\.count).reduce(0, +), "the fixtures hold no OSC 9 / 777")
    }
}
