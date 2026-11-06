import Foundation
import os
import Testing

/// The long fuzz run's scheduler, seeds, replay parsing and failure reporting (brief T18 A), with fake checks so they
/// run in `make test` in well under a second.
struct LongFuzzSchedulerTests {
    private static let shortRun: Duration = .milliseconds(150)
    private static let shortHangThreshold: Duration = .milliseconds(60)
    private static let fastWatchdog: Duration = .milliseconds(10)
    private static let workerCounts = [1, 3, 8]
    private static let rounds = 5

    /// Input `i` of a family has the seed the bounded test gives input `i`.
    @Test func indexMapsToTheBoundedTestsSeed() {
        let bounded: [LongFuzzFamily: UInt64] = [
            .parserRandom: FuzzConfiguration.randomBytesSeed, .parserGrammar: FuzzConfiguration.grammarSeed,
            .screenRandom: ScreenFuzzConfiguration.randomBytesSeed, .screenGrammar: ScreenFuzzConfiguration.grammarSeed,
            .scrollback: ScrollbackFuzzTests.seed, .reflowStructure: ReflowFuzzConfiguration.structureSeed,
            .reflowText: ReflowFuzzConfiguration.textSeed, .reflowRoundTrip: ReflowFuzzConfiguration.roundTripSeed,
            .mouse: MouseEncoderFuzzTests.seed,
        ]
        #expect(Set(bounded.keys) == Set(LongFuzzFamily.allCases))
        for (family, base) in bounded {
            for index in [0, 1, 999, 123_456] {
                #expect(family.seed(index: index) == FuzzConfiguration.seed(base: base, index: index))
            }
        }
        #expect(Set(LongFuzzFamily.allCases.map(\.baseSeed)).count == LongFuzzFamily.allCases.count)
    }

    /// The workers' index sets are disjoint and together cover `0 ..< rounds × workers` for every family.
    @Test(arguments: workerCounts)
    func workersOwnDisjointIndexSets(workers: Int) {
        var seen: [Int] = []
        for worker in 0 ..< workers {
            for round in 0 ..< Self.rounds {
                seen.append(LongFuzzRunner.index(round: round, worker: worker, workers: workers))
            }
        }
        #expect(seen.sorted() == Array(0 ..< Self.rounds * workers))
    }

    @Test func replayNamesParse() {
        for family in LongFuzzFamily.allCases {
            #expect(LongFuzzConfiguration.parseReplay("\(family.rawValue):42")
                == LongFuzzReplay(families: [family], indices: 42 ... 42))
            #expect(LongFuzzConfiguration.parseReplay("\(family.rawValue):7-9")
                == LongFuzzReplay(families: [family], indices: 7 ... 9))
        }
        #expect(LongFuzzConfiguration.parseReplay("all:100-250")
            == LongFuzzReplay(families: LongFuzzFamily.allCases, indices: 100 ... 250))
        #expect(LongFuzzConfiguration.parseReplay("all:3")
            == LongFuzzReplay(families: LongFuzzFamily.allCases, indices: 3 ... 3))
        for bad in [
            "", "parser-random", "parser-random:", "nope:1", "mouse:-1", "mouse:x", "all:", "all:5-4", "all:1-",
            "mouse:1-x", "mouse:1-2-3",
        ] {
            #expect(LongFuzzConfiguration.parseReplay(bad) == nil, "\(bad)")
        }
    }

    /// A range replays index by index, every family in order within an index (a worker's order), and reports each
    /// violation in that order.
    @Test func rangeReplaysInWorkerOrder() throws {
        let replay = try #require(LongFuzzReplay.parse("all:4-5"))
        let order = replay.inputs.map { "\($0.family.rawValue):\($0.index)" }
        #expect(order == [4, 5].flatMap { index in LongFuzzFamily.allCases.map { "\($0.rawValue):\(index)" } })
        let found = replay.run { family, index in
            family == .mouse || (index == 5 && family == .parserRandom) ? "x" : nil
        }
        #expect(found.map { "\($0.family.rawValue):\($0.index)" } == ["mouse:4", "parser-random:5", "mouse:5"])
        #expect(!replay.isSingleInput)
        #expect(try #require(LongFuzzReplay.parse("mouse:4")).isSingleInput)
    }

    /// The progress line names each worker's round and the first index a replay must start from.
    @Test func progressLineNamesTheWorkersRounds() {
        let line = LongFuzzReport.progressLine(
            families: [.mouse], stats: [:], rounds: [12, 9, 11], elapsed: .seconds(30)
        )
        #expect(line.hasSuffix("mouse=0 rounds=12,9,11 replay-from=27"))
    }

    /// The runner reports the rounds through the progress hook. The inputs run until a progress line came (then one
    /// reports a violation to end the run), so a loaded machine cannot end the run before the first progress line.
    @Test func runReportsRoundsInProgress() async {
        let lines = OSAllocatedUnfairLock(initialState: [String]())
        var runner = LongFuzzRunner(families: [.mouse], workers: 2, duration: .seconds(30))
        runner.watchdogInterval = Self.fastWatchdog
        runner.progressInterval = Self.fastWatchdog
        runner.check = { _, _ in
            lines.withLock(\.isEmpty) ? nil : "progress seen"
        }
        runner.progress = { line in lines.withLock { $0.append(line) } }
        _ = await runner.run()
        let progress = lines.withLock(\.self)
        #expect(!progress.isEmpty)
        #expect(progress.allSatisfy { $0.contains(" rounds=") && $0.contains(" replay-from=") })
    }

    /// A short run with a recording fake check runs every family, never one input twice.
    @Test func runCoversEveryFamily() async {
        let seen = OSAllocatedUnfairLock(initialState: [String]())
        var runner = LongFuzzRunner(families: LongFuzzFamily.allCases, workers: 3, duration: Self.shortRun)
        runner.watchdogInterval = Self.fastWatchdog
        runner.check = { family, index in
            seen.withLock { $0.append("\(family.rawValue):\(index)") }
            return nil
        }
        let report = await runner.run()
        let inputs = seen.withLock(\.self)
        #expect(report.incidents.isEmpty)
        #expect(Set(inputs).count == inputs.count)
        for family in LongFuzzFamily.allCases {
            #expect((report.stats[family]?.iterations ?? 0) > 0)
        }
        #expect(report.summaryLines.count == LongFuzzFamily.allCases.count + 1)
    }

    /// A violation stops the run and is reported with its family, seed and index.
    @Test func violationIsReportedWithItsSeed() async throws {
        var runner = LongFuzzRunner(families: LongFuzzFamily.allCases, workers: 2, duration: .seconds(5))
        runner.watchdogInterval = Self.fastWatchdog
        runner.check = { family, index in family == .mouse && index == 5 ? "broken" : nil }
        let report = await runner.run()
        let incident = try #require(report.incidents.first)
        #expect(incident == LongFuzzIncident(kind: .failure, family: .mouse, index: 5, detail: "broken"))
        #expect(incident.description.contains("seed=\(LongFuzzReport.hex(LongFuzzFamily.mouse.seed(index: 5)))"))
        #expect(report.wallTime < .seconds(5))
    }

    /// An input that does not end is reported as a hang by the watchdog while it is still running: the run returns
    /// without waiting for it (the stuck input is released only after `run()` returned).
    @Test func stuckInputIsReportedAsAHang() async throws {
        let release = DispatchSemaphore(value: 0)
        var runner = LongFuzzRunner(families: [.screenGrammar], workers: 1, duration: .seconds(5))
        runner.hangThreshold = Self.shortHangThreshold
        runner.watchdogInterval = Self.fastWatchdog
        runner.check = { _, index in
            if index == 3 {
                release.wait()
            }
            return nil
        }
        let report = await runner.run()
        release.signal()
        let incident = try #require(report.incidents.first)
        #expect(incident.kind == .hang)
        #expect(incident.family == .screenGrammar)
        #expect(incident.index == 3)
        #expect(incident.detail.hasPrefix("still running"))
    }
}
