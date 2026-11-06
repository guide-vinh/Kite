import Testing

/// The long fuzz run and the replay of one input (`make fuzz-terminal`, `make fuzz-terminal-replay`; brief T18 A,
/// spec "Test strategy" D). Both are opt-in: skipped unless `KITE_FUZZ_SECONDS` / `KITE_FUZZ_REPLAY` is set, so
/// `make test` never runs them. Results are printed as `KITE-FUZZ…` lines for the make targets to grep.
struct LongFuzzTests {
    @Test(.enabled(if: LongFuzzConfiguration.duration != nil))
    func longRunKeepsEveryInvariant() async throws {
        let duration = try #require(LongFuzzConfiguration.duration)
        let runner = LongFuzzRunner(
            families: LongFuzzFamily.allCases,
            workers: LongFuzzConfiguration.workerCount,
            duration: duration,
            progress: { print($0) }
        )
        let report = await runner.run()
        for incident in report.incidents {
            print(incident)
            Issue.record(Comment(rawValue: incident.description))
        }
        for line in report.summaryLines {
            print(line)
        }
        // A failure stops the run early; only a clean run must have reached every family.
        for family in LongFuzzFamily.allCases where report.incidents.isEmpty {
            #expect((report.stats[family]?.iterations ?? 0) > 0, "family \(family.rawValue) never ran")
        }
    }

    @Test(.enabled(if: LongFuzzConfiguration.replay != nil))
    func replayOneInput() throws {
        let replay = try #require(LongFuzzConfiguration.replay)
        let clock = ContinuousClock()
        var violation: String?
        let time = clock.measure {
            violation = replay.family.violation(index: replay.index)
        }
        print(
            "KITE-FUZZ-REPLAY family=\(replay.family.rawValue) index=\(replay.index) "
                + "seed=\(LongFuzzReport.hex(replay.family.seed(index: replay.index))) time=\(time) "
                + "result=\(violation ?? "ok")"
        )
        #expect(violation == nil, "\(violation ?? "")")
    }
}
