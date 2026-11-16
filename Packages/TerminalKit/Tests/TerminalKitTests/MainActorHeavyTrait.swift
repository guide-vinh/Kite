import Testing

/// Runs each test case of a suite alone among every test marked `.mainActorHeavy`: tests that keep the main actor
/// busy for long stretches without a suspension (debug-build pixel scans, many views and windows, megabyte pastes).
///
/// The main actor runs its jobs in order. When Swift Testing starts every suite at once, the first jobs of all these
/// tests are queued ahead of everything a real-shell test then waits for on the main actor (the spawn's result, the
/// shell's output). Measured on full TerminalKit runs (brief 50-peer-f2): a Kite session needed 33–51 s from `start()`
/// to `.running` against the suites' 1 min hang guard (18–46 ms with `--no-parallel`), and these suites held the main
/// thread for about three quarters of the sampled time; with this trait, 22–31 s. The main actor runs them one after
/// another anyway, so waiting for them here, off the main actor, costs the run no time.
struct MainActorHeavyTrait: SuiteTrait, TestTrait, TestScoping {
    private static let lock = MainActorHeavyLock()

    var isRecursive: Bool {
        true
    }

    /// Each test case, not the suite or a parameterized test as a whole: those would hold the lock while their own
    /// cases wait for it.
    func scopeProvider(for _: Test, testCase: Test.Case?) -> Self? {
        testCase == nil ? nil : self
    }

    func provideScope(
        for _: Test,
        testCase _: Test.Case?,
        performing function: @Sendable () async throws -> Void
    ) async throws {
        await Self.lock.acquire()
        do {
            try await function()
        } catch {
            await Self.lock.release()
            throw error
        }
        await Self.lock.release()
    }
}

extension Trait where Self == MainActorHeavyTrait {
    /// The test keeps the main actor busy for long stretches: see `MainActorHeavyTrait`.
    static var mainActorHeavy: Self {
        Self()
    }
}
