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
    func replayInputs() throws {
        let replay = try #require(LongFuzzConfiguration.replay)
        let clock = ContinuousClock()
        var violations: [(family: LongFuzzFamily, index: Int, violation: String)] = []
        let time = clock.measure {
            violations = replay.run()
        }
        if replay.isSingleInput, let input = replay.inputs.first {
            print(Self.replayLine(input.family, input.index, time: time, result: violations.first?.violation ?? "ok"))
        } else {
            for found in violations {
                print(Self.replayLine(found.family, found.index, time: nil, result: found.violation))
            }
            let families = replay.families.count == 1 ? replay.families[0].rawValue : LongFuzzReplay.allFamilies
            print(
                "KITE-FUZZ-REPLAY family=\(families) from=\(replay.indices.lowerBound) to=\(replay.indices.upperBound) "
                    + "inputs=\(replay.inputs.count) failures=\(violations.count) time=\(time)"
            )
        }
        #expect(violations.isEmpty, "\(violations.map { "\($0.family.rawValue):\($0.index): \($0.violation)" })")
    }

    private static func replayLine(_ family: LongFuzzFamily, _ index: Int, time: Duration?, result: String) -> String {
        "KITE-FUZZ-REPLAY family=\(family.rawValue) index=\(index) seed=\(LongFuzzReport.hex(family.seed(index: index)))"
            + (time.map { " time=\($0)" } ?? "") + " result=\(result)"
    }
}
