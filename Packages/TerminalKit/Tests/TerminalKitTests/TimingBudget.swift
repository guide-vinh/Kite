import Foundation
import Testing

/// Tests that assert a wall-clock budget (a click, a frame, a main-thread stall) carry both traits:
/// `@Test(.tags(.timingBudget), .runsTimingBudget)`. They run by default, so `make test` runs them at their full
/// budgets. The gate workflow on a GitHub-hosted runner, a slower machine, sets `KITE_SKIP_TIMING_BUDGET_TESTS=1`
/// and skips them (DECISIONS 2026-11-21, PO-approved). `scripts/check-timing-budget-tags.sh` checks that every test
/// file measuring elapsed time carries the traits or is a reviewed exemption.
enum TimingBudget {
    static let skipVariable = "KITE_SKIP_TIMING_BUDGET_TESTS"
    static let isSkipped = ProcessInfo.processInfo.environment[skipVariable] != nil
    static let skipComment: Comment = "timing budget: skipped where KITE_SKIP_TIMING_BUDGET_TESTS is set"
}

extension Tag {
    @Tag static var timingBudget: Self
}

extension Trait where Self == ConditionTrait {
    /// Disabled where `KITE_SKIP_TIMING_BUDGET_TESTS` is set (the gate runner), enabled everywhere else.
    static var runsTimingBudget: Self {
        .disabled(if: TimingBudget.isSkipped, TimingBudget.skipComment)
    }
}
