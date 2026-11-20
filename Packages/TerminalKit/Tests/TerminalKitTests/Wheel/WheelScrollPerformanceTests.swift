import AppKit
import Testing

/// Brief KX-07: a trackpad swipe (up, then down) into a real view of each engine, 3 runs, a fresh view each, after
/// the parity stream filled it (`WheelHarness`). Opt-in (`KITE_PERF_TESTS=1`), numbers only (`KITE-TERM-PERF`).
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct WheelScrollPerformanceTests {
    @Test(arguments: WheelHarness.Case.allCases)
    func swipe(_ testCase: WheelHarness.Case) async throws {
        for run in 1 ... TermPerfReport.runs {
            let kite = try WheelKiteDriver()
            try await measure(kite, testCase, run: run)
            let swiftTerm = try WheelSwiftTermDriver()
            try await measure(swiftTerm, testCase, run: run)
        }
    }

    private func measure(_ driver: some WheelEngineDriver, _ testCase: WheelHarness.Case, run: Int) async throws {
        defer { driver.close() }
        WheelHarness.prepare(driver, testCase)
        let result = try await WheelHarness.swipe(driver, testCase)
        TermPerfReport.run("wheel-\(driver.name)-\(testCase.rawValue)", run: run, WheelHarness.fields(result))
        #expect(result.eventCount > 0)
    }
}
