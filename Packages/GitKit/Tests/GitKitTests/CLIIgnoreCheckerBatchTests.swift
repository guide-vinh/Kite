import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Batching of `git check-ignore` arguments, with real git and with a fake runner.
struct CLIIgnoreCheckerBatchTests {
    @Test func emptyInputRunsNothing() async throws {
        let runner = FakeProcessRunner(outcomes: [])
        let checker = FakeGit.checker(runner)

        let ignored = try await checker.ignoredPaths([], repositoryRoot: FakeGit.root)
        let outsideOnly = try await checker.ignoredPaths(
            [FakeGit.base.appendingPathComponent("elsewhere.log"), FakeGit.root], repositoryRoot: FakeGit.root
        )

        #expect(ignored.isEmpty)
        #expect(outsideOnly.isEmpty)
        #expect(await runner.calls.isEmpty)
    }

    @Test func smallLimitsGiveSameResultAsOneBatch() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("batches")
        try sandbox.write(".gitignore", "*.log\n", in: repository)
        try await sandbox.commitAll("ignore", in: repository)
        var inputs: [URL] = []
        var expected: Set<URL> = []
        for index in 0 ..< 14 {
            let file = try sandbox.write("f\(index).\(index.isMultiple(of: 2) ? "log" : "txt")", "", in: repository)
            inputs.append(file)
            if index.isMultiple(of: 2) {
                expected.insert(file)
            }
        }

        let unbatched = try await sandbox.makeIgnoreChecker().ignoredPaths(inputs, repositoryRoot: repository)
        let byCount = try await sandbox.makeIgnoreChecker(maxPaths: 3).ignoredPaths(inputs, repositoryRoot: repository)
        let byBytes = try await sandbox.makeIgnoreChecker(maxBytes: 16).ignoredPaths(inputs, repositoryRoot: repository)

        #expect(unbatched == expected)
        #expect(byCount == expected)
        #expect(byBytes == expected)
    }

    @Test func fakeRunnerSeesExactBatches() async throws {
        let noneIgnored = Result<ProcessResult, ProcessError>.success(FakeGit.result(.exited(1)))
        let runner = FakeProcessRunner(outcomes: Array(repeating: noneIgnored, count: 5))
        // Byte limit 14: "a.log" costs 6, so two fit; "a-very-long-name.log" (21) exceeds it and goes alone.
        let checker = FakeGit.checker(runner, maxPaths: 3, maxBytes: 14)
        let names = ["a.log", "b.log", "c.log", "a-very-long-name.log", "d", "e", "f", "g"]
        let inputs = names.map { FakeGit.root.appendingPathComponent($0) }

        let ignored = try await checker.ignoredPaths(inputs, repositoryRoot: FakeGit.root)

        #expect(ignored.isEmpty)
        let calls = await runner.calls
        let arguments = GitCommandRunner.globalOptions + ["check-ignore", "-z", "--stdin"]
        #expect(calls.map(\.arguments) == Array(repeating: arguments, count: 5))
        #expect(calls.map(\.standardInput) == [
            Data("a.log\0b.log\0".utf8),
            Data("c.log\0".utf8),
            Data("a-very-long-name.log\0".utf8),
            Data("d\0e\0f\0".utf8),
            Data("g\0".utf8),
        ])
    }

    @Test func stdinPayloadIsNULTerminatedUTF8() {
        #expect(CLIIgnoreChecker.input([]) == Data())
        #expect(CLIIgnoreChecker.input(["-x.log", "tệp\nmới"]) == Data("-x.log\0tệp\nmới\0".utf8))
    }

    @Test func batcherRespectsCountAndBytes() {
        #expect(ArgumentBatcher.batches([], maxCount: 2, maxBytes: 100).isEmpty)
        #expect(ArgumentBatcher.batches(["a", "b", "c"], maxCount: 2, maxBytes: 100) == [["a", "b"], ["c"]])
        // Each one-letter argument costs 2 bytes.
        #expect(ArgumentBatcher.batches(["a", "b", "c"], maxCount: 10, maxBytes: 4) == [["a", "b"], ["c"]])
        #expect(ArgumentBatcher.batches(["toolong", "a"], maxCount: 10, maxBytes: 4) == [["toolong"], ["a"]])
        #expect(ArgumentBatcher.byteCost(of: "tệp") == 6)
    }
}
