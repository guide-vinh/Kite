import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Error mapping of `CLIGitService` and `CLIIgnoreChecker` with a fake runner.
struct GitServiceFailureTests {
    private typealias Outcome = Result<ProcessResult, ProcessError>

    static let processErrors: [ProcessError] = [
        .timedOut(executable: FakeGit.executable, timeout: GitKitTiming.repositoryProbeTimeout),
        .cancelled(executable: FakeGit.executable),
        .launchFailed(executable: FakeGit.executable, reason: "denied"),
    ]

    @Test(arguments: processErrors)
    func runnerErrorsAreWrapped(_ processError: ProcessError) async {
        let service = FakeGit.service(FakeProcessRunner(outcomes: [.failure(processError)]))
        await #expect(throws: GitError.processFailed(processError)) {
            try await service.status(at: FakeGit.root)
        }
        let checker = FakeGit.checker(FakeProcessRunner(outcomes: [.failure(processError)]))
        await #expect(throws: GitError.processFailed(processError)) {
            try await checker.ignoredPaths([FakeGit.root.appendingPathComponent("a")], repositoryRoot: FakeGit.root)
        }
    }

    @Test func statusTimeoutAfterSuccessfulProbeIsWrapped() async {
        let timedOut = ProcessError.timedOut(executable: FakeGit.executable, timeout: GitKitTiming.statusTimeout)
        let service = FakeGit.service(FakeProcessRunner(
            outcomes: [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [.failure(timedOut)]
        ))
        await #expect(throws: GitError.processFailed(timedOut)) {
            try await service.status(at: FakeGit.root)
        }
    }

    @Test func missingGitNeverRunsAProcess() async {
        let runner = FakeProcessRunner(outcomes: [])
        await #expect(throws: GitError.gitNotFound) {
            try await FakeGit.service(runner, locator: nil).status(at: FakeGit.root)
        }
        await #expect(throws: GitError.gitNotFound) {
            try await FakeGit.checker(runner, locator: nil)
                .ignoredPaths([FakeGit.root.appendingPathComponent("a")], repositoryRoot: FakeGit.root)
        }
        #expect(await runner.calls.isEmpty)
    }

    static let probeFailures: [(ProcessResult, GitError)] = [
        (
            FakeGit.result(.exited(128), stderr: "fatal: detected dubious ownership in repository"),
            .commandFailed(exitCode: 128)
        ),
        (
            FakeGit.result(
                .exited(128),
                stderr: "fatal: not a git repository (or any of the parent directories): .git"
            ),
            .notARepository
        ),
        (FakeGit.result(.exited(1), stderr: "fatal: not a git repository"), .commandFailed(exitCode: 1)),
        (FakeGit.result(.exited(129)), .commandFailed(exitCode: 129)),
        (FakeGit.result(.signaled(9)), .commandFailed(exitCode: -9)),
        (FakeGit.result(.exited(0), stdout: "/only/one/line\n"), .parseFailed(detail: "rev-parse line count")),
        (FakeGit.result(.exited(0), stdout: "/a\n/b\n/c\n/d\n/e\n"), .parseFailed(detail: "rev-parse line count")),
        (
            FakeGit.result(.exited(0), stdout: "/a\n/b\n/c\n/d"),
            .parseFailed(detail: "rev-parse output not newline-terminated")
        ),
        (FakeGit.result(.exited(0), stdout: "/a\n\n/c\n/d\n"), .parseFailed(detail: "rev-parse line")),
    ]

    @Test(arguments: probeFailures)
    func probeFailureMapping(_ result: ProcessResult, _ expected: GitError) async {
        let runner = FakeProcessRunner(outcomes: [.success(result)])
        await #expect(throws: expected) {
            try await FakeGit.service(runner).status(at: FakeGit.root)
        }
        #expect(await runner.calls.count == 1)
    }

    @Test func probeRejectsInvalidUTF8() async {
        var output = Data(FakeGit.probeOutput.utf8)
        output.insert(0xFF, at: 1)
        let runner = FakeProcessRunner(outcomes: [.success(ProcessResult(
            status: .exited(0), standardOutput: output, standardError: Data()
        ))])
        await #expect(throws: GitError.parseFailed(detail: "rev-parse line")) {
            try await FakeGit.service(runner).status(at: FakeGit.root)
        }
    }

    @Test func statusNonZeroExitIsMapped() async {
        let failed = Outcome.success(FakeGit.result(.exited(128), stderr: "fatal: index file corrupt"))
        let service = FakeGit.service(FakeProcessRunner(
            outcomes: [FakeGit.probeSuccess] + FakeGit.noFilterOverrides + [failed]
        ))
        await #expect(throws: GitError.commandFailed(exitCode: 128)) {
            try await service.status(at: FakeGit.root)
        }
    }

    @Test func checkIgnoreFailuresAreMapped() async {
        let file = FakeGit.root.appendingPathComponent("a.log")
        let cases: [(ProcessResult, GitError)] = [
            (FakeGit.result(.exited(128), stderr: "fatal: not a git repository"), .notARepository),
            (FakeGit.result(.exited(128), stderr: "fatal: pathspec is in submodule"), .commandFailed(exitCode: 128)),
            (
                FakeGit.result(.exited(0), stdout: "not-sent.log\0"),
                .parseFailed(detail: "check-ignore reported a path that was not sent")
            ),
            (
                FakeGit.result(.exited(0), stdout: "a.log"),
                .parseFailed(detail: "check-ignore output not NUL-terminated")
            ),
        ]
        for (result, expected) in cases {
            let checker = FakeGit.checker(FakeProcessRunner(outcomes: [.success(result)]))
            await #expect(throws: expected) {
                try await checker.ignoredPaths([file], repositoryRoot: FakeGit.root)
            }
        }
    }
}
