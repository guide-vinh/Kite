import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitDiffService` and `CLIGitIndexService` (fake runner).
struct GitDiffIndexInvocationTests {
    private typealias Expected = ExpectedGitCall
    private static let diffOptions = ["--no-color", "--no-ext-diff", "--no-textconv"]

    @Test func stagedRenameDiffCall() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(0), Expected.exit(0)])
        let request = GitDiffRequest(
            path: GitRepositoryPath("new"),
            originalPath: GitRepositoryPath("old"),
            source: .staged
        )

        #expect(try await FakeGit.diffService(runner).diff(request, in: FakeGit.root) == .noChanges)

        #expect(await runner.calls == [
            Expected.probe,
            Self.unmergedQuery("new"),
            Expected.call(
                ["diff"] + Self.diffOptions + ["--find-renames", "--submodule=short", "--cached", "--", "new", "old"],
                timeout: GitKitTiming.diffTimeout, literal: true
            ),
        ])
        #expect(await runner.outputLimits == [nil, nil, GitKitLimits.diffMaxOutputBytes])
    }

    private static func unmergedQuery(_ path: String) -> FakeProcessRunner.Call {
        Expected.call(
            ["ls-files", "--unmerged", "-z", "--", path], timeout: GitKitTiming.unmergedQueryTimeout, literal: true
        )
    }

    @Test func unmergedPathSkipsTheDiffAndUntrackedSkipsTheQuery() async throws {
        let stages = "100644 \(Expected.oid) 1\ta b\u{0}100644 \(Expected.oid) 2\ta b\u{0}"
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(0, stages),
            FakeGit.probeSuccess, Expected.exit(0, stages),
            FakeGit.probeSuccess, Expected.exit(128),
            FakeGit.probeSuccess,
        ] + FakeGit.noFilterOverrides + [Expected.exit(0)])
        let service = FakeGit.diffService(runner)
        let path = GitRepositoryPath("a b")

        #expect(try await service.diff(GitDiffRequest(path: path, source: .staged), in: FakeGit.root) == .unmerged)
        #expect(try await service.diff(GitDiffRequest(path: path, source: .unstaged), in: FakeGit.root) == .unmerged)
        await #expect(throws: GitError.commandFailed(exitCode: 128)) {
            try await service.diff(GitDiffRequest(path: path, source: .staged), in: FakeGit.root)
        }
        #expect(try await service.diff(GitDiffRequest(path: path, source: .untracked), in: FakeGit.root)
            == .noChanges)

        let calls = await runner.calls
        #expect(calls.count == 10)
        #expect([calls[1], calls[3], calls[5]] == Array(repeating: Self.unmergedQuery("a b"), count: 3))
        #expect(Array(calls[7 ... 8]) == Expected.filterGuard())
        #expect(calls[9].arguments.contains("--no-index"))
        #expect(!calls.contains { $0.arguments.contains("--cached") })
    }

    @Test func unstagedAndUntrackedDiffArguments() throws {
        let unstaged = GitDiffRequest(path: GitRepositoryPath("f"), source: .unstaged)
        let untracked = GitDiffRequest(path: GitRepositoryPath("f"), source: .untracked)
        #expect(try CLIGitDiffService.arguments(for: unstaged)
            == Self.diffOptions + ["--find-renames", "--submodule=short", "--", "f"])
        #expect(try CLIGitDiffService.arguments(for: untracked)
            == ["--no-index"] + Self.diffOptions + ["--", "/dev/null", "f"])
    }

    @Test func untrackedDiffAcceptsExitOneAndTruncationIsTooLarge() async throws {
        let patch = "diff --git a/f b/f\nnew file mode 100644\n@@ -0,0 +1 @@\n+x\n"
        let truncated = ProcessResult(
            status: .signaled(15), standardOutput: Data("diff".utf8), standardError: Data(), isOutputTruncated: true
        )
        let guarded = { (outcome: Result<ProcessResult, ProcessError>) in
            [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [outcome]
        }
        let runner = FakeProcessRunner(
            outcomes: guarded(Expected.exit(1, patch)) + guarded(.success(truncated)) + guarded(Expected.exit(2))
        )
        let service = FakeGit.diffService(runner)
        let untracked = GitDiffRequest(path: GitRepositoryPath("f"), source: .untracked)

        #expect(try await service.diff(untracked, in: FakeGit.root)
            == .diff(GitFileDiff(change: .added, newMode: "100644", hunks: [GitDiffHunk(
                oldStart: 0, oldCount: 0, newStart: 1, newCount: 1, heading: "",
                lines: [GitDiffLine(kind: .addition, text: "x", oldLineNumber: nil, newLineNumber: 1)]
            )])))
        #expect(try await service.diff(untracked, in: FakeGit.root) == .tooLarge)
        await #expect(throws: GitError.commandFailed(exitCode: 2)) {
            try await service.diff(untracked, in: FakeGit.root)
        }
    }

    @Test func stageSendsNulTerminatedExactBytes() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(0)])
        let paths = [GitRepositoryPath("a b"), GitRepositoryPath(bytes: [0x6C, 0xFF, 0x0A, 0x2A])]

        try await FakeGit.indexService(runner).stage(paths, in: FakeGit.root)

        #expect(await runner.calls.last == Expected.call(
            ["add", "--pathspec-from-file=-", "--pathspec-file-nul"], timeout: GitKitTiming.indexUpdateTimeout,
            write: true, literal: true, runsHooks: true,
            standardInput: Data([0x61, 0x20, 0x62, 0, 0x6C, 0xFF, 0x0A, 0x2A, 0])
        ))
    }

    @Test func unstageUsesRestoreWhenBornAndResetWhenUnborn() async throws {
        let stdin = Data([0x61, 0])
        let pathspecs = ["--pathspec-from-file=-", "--pathspec-file-nul"]
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.found, Expected.exit(0),
            FakeGit.probeSuccess, Expected.missing, Expected.exit(0),
        ])
        let service = FakeGit.indexService(runner)

        try await service.unstage([GitRepositoryPath("a")], in: FakeGit.root)
        try await service.unstage([GitRepositoryPath("a")], in: FakeGit.root)

        let calls = await runner.calls
        #expect(calls[1] == Expected.verify("HEAD"))
        #expect(calls[2] == Expected.call(
            ["restore", "--staged"] + pathspecs, timeout: GitKitTiming.indexUpdateTimeout, write: true, literal: true,
            runsHooks: true,
            standardInput: stdin
        ))
        #expect(calls[5] == Expected.call(
            ["reset", "-q"] + pathspecs, timeout: GitKitTiming.indexUpdateTimeout, write: true, literal: true,
            runsHooks: true,
            standardInput: stdin
        ))
    }

    @Test func allAndDiscardCalls() async throws {
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(0),
            FakeGit.probeSuccess, Expected.found, Expected.exit(0),
            FakeGit.probeSuccess, Expected.missing, Expected.exit(0),
            FakeGit.probeSuccess, Expected.exit(0),
        ])
        let service = FakeGit.indexService(runner)
        let timeout = GitKitTiming.indexUpdateTimeout

        try await service.stageAll(in: FakeGit.root)
        try await service.unstageAll(in: FakeGit.root)
        try await service.unstageAll(in: FakeGit.root)
        try await service.discardWorktreeChangesDestructively([GitRepositoryPath("x")], in: FakeGit.root)

        let calls = await runner.calls
        #expect(calls[1] == Expected.call(["add", "-A"], timeout: timeout, write: true, literal: true, runsHooks: true))
        #expect(calls[4] == Expected.call(
            ["restore", "--staged", "--", "."], timeout: timeout, write: true, literal: true, runsHooks: true
        ))
        #expect(calls[7] == Expected.call(
            ["rm", "--cached", "-r", "-q", "--ignore-unmatch", "--", "."], timeout: timeout, write: true, literal: true,
            runsHooks: true
        ))
        #expect(calls[9] == Expected.call(
            ["restore", "--worktree", "--pathspec-from-file=-", "--pathspec-file-nul"], timeout: timeout, write: true,
            literal: true, runsHooks: true, standardInput: Data([0x78, 0])
        ))
    }

    @Test func cleanIsBatchedByCountAndBytes() async throws {
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess] + Array(repeating: Expected.exit(0), count: 3))
        // Costs (utf8 + 1): a=2, bb=3, ccc=4, d=2. At most 2 paths and 5 bytes per batch:
        // [a, bb] (then the count limit), [ccc] (then the byte limit), [d].
        let service = FakeGit.indexService(runner, cleanMaxPaths: 2, cleanMaxBytes: 5)

        try await service.deleteUntrackedFilesDestructively(
            ["a", "bb", "ccc", "d"].map { GitRepositoryPath($0) }, in: FakeGit.root
        )

        let clean = { (paths: [String]) in
            Expected.call(
                ["clean", "-f", "-q", "--"] + paths,
                timeout: GitKitTiming.cleanTimeout,
                write: true,
                literal: true
            )
        }
        #expect(await runner.calls == [Expected.probe, clean(["a", "bb"]), clean(["ccc"]), clean(["d"])])
    }
}
