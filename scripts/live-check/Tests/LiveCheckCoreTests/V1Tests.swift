import Foundation
import LiveCheckCore
import Testing

@Suite("V1 ticker")
struct V1TickerTests {
    @Test func commandIsOnlyPrintfAndSleep() {
        let command = V1Ticker.command(tag: "p3")
        #expect(command == "i=0; while :; do i=$((i+1)); printf 'V1-%s %d\\n' p3 \"$i\"; sleep 1; done")
    }

    @Test func lastCountIgnoresTheTypedCommandAndOtherTags() {
        let text = """
        % \(V1Ticker.command(tag: "p3"))
        V1-p3 1
        V1-p3 2
        V1-p30 99
        V1-p4 50
          V1-p3 3
        """
        #expect(V1Ticker.lastCount(in: text, tag: "p3") == 3)
        #expect(V1Ticker.lastCount(in: "% " + V1Ticker.command(tag: "p3"), tag: "p3") == nil)
        #expect(V1Ticker.lastCount(in: "", tag: "p3") == nil)
    }

    @Test func markerShowsOnlyOnItsOwnLine() {
        #expect(V1Ticker.showsMarker(in: "% printf 'V1-%s\\n' done\nV1-done\n%", tag: "done"))
        #expect(!V1Ticker.showsMarker(in: "% printf 'V1-%s\\n' done", tag: "done"))
        #expect(!V1Ticker.showsMarker(in: "V1-done-later", tag: "done"))
    }
}

@Suite("V1 latency statistics")
struct V1LatencyStatsTests {
    @Test func minMedianMax() {
        let odd = V1LatencyStats(milliseconds: [30, 10, 20])
        #expect(odd.minimum == 10 && odd.median == 20 && odd.maximum == 30)
        #expect(V1LatencyStats(milliseconds: [10, 40, 20, 30]).median == 25)
        #expect(odd.summary == "n 3, min 10.0 ms, median 20.0 ms, max 30.0 ms")
    }

    @Test func boundIsStrictAndEmptyNeverPasses() {
        #expect(V1LatencyStats(milliseconds: [99.9]).allUnder(.milliseconds(100)))
        #expect(!V1LatencyStats(milliseconds: [10, 100]).allUnder(.milliseconds(100)))
        #expect(!V1LatencyStats(milliseconds: []).allUnder(.milliseconds(100)))
        #expect(V1LatencyStats(milliseconds: []).summary == "n 0")
    }

    @Test func durationsConvert() {
        #expect(V1LatencyStats([.milliseconds(12), .seconds(1)]).milliseconds == [12, 1000])
        #expect(V1LatencyStats.milliseconds(.microseconds(1500)) == 1.5)
    }
}

@Suite("V1 rail tile value")
struct V1RailTileStateTests {
    @Test func readsTheParts() {
        let current = V1RailTileState(value: "current project, terminal running, terminal bell rang")
        #expect(current.isCurrent && current.attention == .bell && !current.isClaudeRunning)
        let other = V1RailTileState(value: "branch main, terminal running, Claude running")
        #expect(!other.isCurrent && !other.hasAttentionMark && other.isClaudeRunning)
    }

    @Test func currentOnlyAsTheFirstPartAndNilIsNothing() {
        #expect(!V1RailTileState(value: "branch current project").isCurrent)
        #expect(V1RailTileState(value: nil) == V1RailTileState(value: ""))
        #expect(!V1RailTileState(value: nil).isCurrent)
    }
}

@Suite("V1 launch log and footprint")
struct V1LaunchAndMemoryTests {
    @Test func launchLines() {
        let output = """
        2026-11-11 11:00:00.1 Df KiteAgentCheck[1:2] [com.kite.app.agentcheck:App] Launch: first window after 412 ms
        2026-11-11 11:00:05.1 Df KiteAgentCheck[3:4] [com.kite.app.agentcheck:App] Restored 1 project windows
        2026-11-11 11:00:09.1 Df KiteAgentCheck[5:6] [com.kite.app.agentcheck:App] Launch: first window after 389 ms
        """
        #expect(V1LaunchLog.milliseconds(in: output) == [412, 389])
        #expect(V1LaunchLog.milliseconds(in: "nothing") == [])
        #expect(V1LaunchLog.arguments(subsystem: "com.kite.app.agentcheck", lastSeconds: 5)
            == [
                "show",
                "--last",
                "5s",
                "--style",
                "compact",
                "--predicate",
                "subsystem == \"com.kite.app.agentcheck\"",
            ])
    }

    @Test func footprintOutput() {
        let output = "Auxiliary data:\n    phys_footprint: 2528 KB\n    phys_footprint_peak: 2544 KB\n"
        #expect(V1Footprint.bytes(fromFootprint: output) == Int64(2528 * 1024))
        #expect(V1Footprint.bytes(fromFootprint: "    phys_footprint: 182 MB") == Int64(182 * 1024 * 1024))
        #expect(V1Footprint.bytes(fromFootprint: "nothing") == nil)
    }

    @Test func vmmapOutput() {
        let output = "Physical footprint:         123.5M\nPhysical footprint (peak):  130.0M\n"
        #expect(V1Footprint.bytes(fromVmmap: output) == Int64(123.5 * 1024 * 1024))
        #expect(V1Footprint.bytes(fromVmmap: "Physical footprint (peak):  130.0M") == nil)
        #expect(V1Footprint.text(bytes: 3 * 1024 * 1024 / 2) == "1.5 MiB")
    }
}

@Suite("V1 replay summary")
struct V1ReplaySummaryTests {
    static func line(_ file: String, text: Int = 0, modes: Int = 0, consistent: String = "yes") -> String {
        "LocalClaude replay: \(file): checkpoints 12; screen 0, text \(text), attributes 0, cursor 0, modes \(modes), "
            + "replies 0; self-consistent \(consistent)"
    }

    @Test func passesWhenEveryRecordingRendersLikeTheReference() {
        let output = [
            Self.line("a.termrec", modes: 3), "LocalClaude replay: a.termrec: report in reports/a.txt",
            Self.line("b.termrec"), "LocalClaude replay: done, 2 recording(s), reports in reports/",
        ].joined(separator: "\n")
        let summary = V1ReplaySummary(output: output)
        #expect(summary.passes)
        #expect(summary.files.map(\.name) == ["a.termrec", "b.termrec"])
        #expect(summary.files.first?.counts["modes"] == 3)
    }

    @Test func failsOnRenderDifferencesInconsistencyOrMissingLines() {
        let done = "LocalClaude replay: done, 1 recording(s), reports in reports/"
        #expect(!V1ReplaySummary(output: Self.line("a", text: 1) + "\n" + done).passes)
        #expect(!V1ReplaySummary(output: Self.line("a", consistent: "no") + "\n" + done).passes)
        #expect(!V1ReplaySummary(output: Self.line("a")).passes)
        #expect(!V1ReplaySummary(output: "LocalClaude replay: done, 0 recording(s), reports in reports/").passes)
        #expect(!V1ReplaySummary(output: Self.line("a") + "\nLocalClaude replay: done, 2 recording(s)").passes)
    }
}
