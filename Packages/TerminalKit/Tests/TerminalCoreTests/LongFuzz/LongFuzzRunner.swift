import Foundation
import os

/// Runs the long fuzz (brief T18 A): `workers` threads until `duration` has passed. Worker `w` runs rounds
/// `r = 0, 1, …`; in each round it runs input `r × workers + w` of every family in turn, so the workers own disjoint,
/// deterministic index sets and every family advances evenly. Each input is timed; the caller's task is the watchdog:
/// it looks at the inputs in flight every `watchdogInterval`, and one running longer than `hangThreshold` is reported
/// as a hang and ends the run at once (its thread is abandoned, so a real infinite loop cannot stall the run). The
/// first failure or hang stops every worker.
struct LongFuzzRunner: Sendable {
    let families: [LongFuzzFamily]
    let workers: Int
    let duration: Duration
    var hangThreshold = LongFuzzConfiguration.hangThreshold
    var watchdogInterval = LongFuzzConfiguration.watchdogInterval
    var progressInterval = LongFuzzConfiguration.progressInterval
    /// Runs one input; the bounded tests' checks by default, a fake in the runner's own tests.
    var check: @Sendable (LongFuzzFamily, Int) -> String? = { $0.violation(index: $1) }
    /// Receives the progress lines.
    var progress: @Sendable (String) -> Void = { _ in }

    /// Input index of `worker`'s round `round`.
    static func index(round: Int, worker: Int, workers: Int) -> Int {
        round * workers + worker
    }

    func run() async -> LongFuzzReport {
        let clock = ContinuousClock()
        let start = clock.now
        let deadline = start + duration
        let state = OSAllocatedUnfairLock(initialState: LongFuzzState(workers: workers))
        for worker in 0 ..< workers {
            let thread = Thread { [self] in
                work(worker: worker, state: state, deadline: deadline)
            }
            thread.start()
        }
        await watch(state, clock: clock, start: start)
        let final = state.withLock(\.self)
        return LongFuzzReport(
            families: families,
            stats: final.stats,
            incidents: final.incidents,
            wallTime: clock.now - start,
            workers: workers
        )
    }

    private func work(worker: Int, state: OSAllocatedUnfairLock<LongFuzzState>, deadline: ContinuousClock.Instant) {
        let clock = ContinuousClock()
        var round = 0
        while true {
            for family in families {
                let index = Self.index(round: round, worker: worker, workers: workers)
                let begun = clock.now
                let current = round
                guard state.withLock({
                    $0.begin(
                        worker: worker,
                        round: current,
                        family: family,
                        index: index,
                        now: begun,
                        deadline: deadline
                    )
                }) else {
                    return
                }
                let violation = check(family, index)
                let time = clock.now - begun
                state.withLock {
                    $0.finish(worker: worker, time: time, violation: violation, hangThreshold: hangThreshold)
                }
            }
            round += 1
        }
    }

    /// Returns when every worker has ended, or at once when an input in flight is over the hang threshold.
    private func watch(
        _ state: OSAllocatedUnfairLock<LongFuzzState>,
        clock: ContinuousClock,
        start: ContinuousClock.Instant
    ) async {
        var nextProgress = start + progressInterval
        while true {
            // Cancellation only ends the wait early; the next look still sees the workers' state.
            try? await Task.sleep(for: watchdogInterval)
            let now = clock.now
            let (isDone, stats, rounds) = state.withLock { state in
                (
                    state.reportStalls(now: now, hangThreshold: hangThreshold) || state.allEnded,
                    state.stats,
                    state.rounds
                )
            }
            if isDone {
                return
            }
            if now >= nextProgress {
                nextProgress = now + progressInterval
                progress(LongFuzzReport.progressLine(
                    families: families, stats: stats, rounds: rounds, elapsed: now - start
                ))
            }
        }
    }
}
