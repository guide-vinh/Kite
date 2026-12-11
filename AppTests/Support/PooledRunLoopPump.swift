import Foundation

/// Runs main-thread work whose autoreleased objects must go while the test waits (WINREL).
///
/// Tests run nested in XCTest's synchronous wait, whose loop pops no autorelease pool per turn, and AppKit retains and
/// autoreleases every window at each turn (`-[NSApplication updateWindows]` reads its weak window list): a window that
/// lives across such a turn is kept until the whole test run ends (hosted probe run 48748390683). `run` does its work in
/// a run-loop block instead, and turns the main run loop itself, one pool per turn, so nothing a turn autoreleases
/// outlives it. Being a run-loop block and not a main-queue job, the main queue (and so main-actor tasks) still runs
/// during those turns. Every pool is pushed and popped inside this one callout.
@MainActor
enum PooledRunLoopPump {
    /// One pumped run-loop turn at most.
    private static let turn: TimeInterval = 0.005

    /// Calls `body` from a main run-loop block and returns its result.
    static func run<Result: Sendable>(_ body: @escaping @MainActor () -> Result) async -> Result {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform {
                // Run-loop blocks of the main run loop run on the main thread.
                MainActor.assumeIsolated {
                    continuation.resume(returning: autoreleasepool { body() })
                }
            }
        }
    }

    /// Turns the main run loop, each turn in its own pool, until `condition` holds or `timeout` passes; to be called
    /// from `run`'s body. Returns whether `condition` holds.
    static func turn(until condition: () -> Bool, timeout: Duration) -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            if condition() {
                return true
            }
            autoreleasepool {
                _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: turn))
            }
        }
        return condition()
    }
}
