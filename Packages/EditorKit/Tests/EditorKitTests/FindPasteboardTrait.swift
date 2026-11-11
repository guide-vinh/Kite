import Testing

/// Runs each test of a suite alone among every test marked `.findPasteboard`. A system find bar searches for the find
/// pasteboard's string and writes it, and that pasteboard is one for the whole machine: `.serialized` keeps one suite's
/// tests apart, but suites still run in parallel, so a find test of another suite could change the string between
/// typing it and a new search (measured: `newTextIsSearchedAgainInBothColumns` then finds nothing, brief 43 Peer 9).
struct FindPasteboardTrait: SuiteTrait, TestTrait, TestScoping {
    private static let lock = FindPasteboardLock()

    var isRecursive: Bool {
        true
    }

    /// Each test, not the suite: a suite holding the lock would wait for its own tests forever.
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

extension Trait where Self == FindPasteboardTrait {
    /// The test uses the system find pasteboard: see `FindPasteboardTrait`.
    static var findPasteboard: Self {
        Self()
    }
}
