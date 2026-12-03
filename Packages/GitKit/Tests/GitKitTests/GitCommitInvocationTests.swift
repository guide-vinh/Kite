import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitCommitService`, environments, and command-wide guarantees (fake runner).
struct GitCommitInvocationTests {
    private typealias Expected = ExpectedGitCall

    @Test func commitCalls() async throws {
        let message = "Tiêu đề\n\nThân"
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(1), Expected.exit(0), Expected.found,
        ])

        let result = try await FakeGit.commitService(runner).commit(message: message, amend: false, in: FakeGit.root)

        #expect(result == GitCommitResult(oid: Expected.oid))
        #expect(await runner.calls == [
            Expected.probe,
            Expected.call(["diff", "--cached", "--quiet"], timeout: GitKitTiming.diffTimeout),
            Expected.call(
                ["commit", "-F", "-"], timeout: GitKitTiming.commitTimeout, write: true, runsHooks: true,
                standardInput: Data(message.utf8)
            ),
            Expected.verify("HEAD"),
        ])
    }

    @Test func amendChecksHeadAndSkipsTheStagedCheck() async throws {
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess,
            Expected.found,
            Expected.exit(0),
            Expected.found,
        ])

        _ = try await FakeGit.commitService(runner).commit(message: "m", amend: true, in: FakeGit.root)

        let calls = await runner.calls
        #expect(calls.map(\.arguments).map { Array($0.drop { $0.hasPrefix("-c") || $0.hasPrefix("core.") }) } == [
            Expected.probeArguments, ["rev-parse", "--verify", "--quiet", "HEAD"], ["commit", "-F", "-", "--amend"],
            ["rev-parse", "--verify", "--quiet", "HEAD"],
        ])
    }

    @Test func failedCommitCarriesCappedOutput() async throws {
        let long = String(repeating: "x", count: GitKitLimits.commitOutputMaxBytes)
        let failure = FakeGit.result(.exited(1), stdout: "out-", stderr: long)
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(1), .success(failure)])

        do {
            _ = try await FakeGit.commitService(runner).commit(message: "m", amend: false, in: FakeGit.root)
            Issue.record("expected commitFailed")
        } catch {
            guard case let .commitFailed(output) = error else {
                Issue.record("expected commitFailed, got \(error)")
                return
            }
            #expect(output.utf8.count == GitKitLimits.commitOutputMaxBytes)
            #expect(output.hasPrefix("out-xxx"))
        }
    }

    @Test func writeAndReadEnvironments() {
        let read = Expected.readEnvironment
        let write = Expected.writeEnvironment
        #expect(read["GIT_OPTIONAL_LOCKS"] == "0")
        #expect(write["GIT_OPTIONAL_LOCKS"] == nil)
        for environment in [read, write] {
            #expect(environment["GIT_TERMINAL_PROMPT"] == "0")
            #expect(environment["LC_ALL"] == "C")
        }
    }

    @Test func timeoutIsProcessFailed() async throws {
        let timedOut = ProcessError.timedOut(executable: FakeGit.executable, timeout: GitKitTiming.commitTimeout)
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.exit(1), .failure(timedOut)])

        await #expect(throws: GitError.processFailed(timedOut)) {
            _ = try await FakeGit.commitService(runner).commit(message: "m", amend: false, in: FakeGit.root)
        }
    }

    /// Every subcommand the services run: none reaches the network.
    @Test func noNetworkSubcommands() {
        let subcommands = [
            CLIGitBranchService.forEachRefSubcommand, CLIGitBranchService.switchSubcommand,
            CLIGitBranchService.branchSubcommand, CLIGitBranchService.stashSubcommand,
            CLIGitBranchService.checkRefFormatSubcommand, SwitchConflictFinder.statusSubcommand,
            SwitchConflictFinder.diffSubcommand, SwitchConflictFinder.lsTreeSubcommand, CLIGitDiffService.subcommand,
            CLIGitIndexService.addSubcommand, CLIGitIndexService.restoreSubcommand, CLIGitIndexService.resetSubcommand,
            CLIGitIndexService.removeSubcommand, CLIGitIndexService.cleanSubcommand, CLIGitCommitService.diffSubcommand,
            CLIGitCommitService.commitSubcommand, GitRefQueries.subcommand, RepositoryProbe.subcommand,
        ]
        #expect(Set(subcommands).isDisjoint(with: ["fetch", "pull", "push", "clone", "ls-remote", "remote"]))
    }

    /// `git stash push` is the stash's own subcommand (the brief prescribes it), not `git push`.
    @Test func stashPushIsTheStashSubcommand() {
        #expect(CLIGitBranchService.stashSubcommand == "stash")
        #expect(CLIGitBranchService.stashArguments.first == "push")
    }

    /// Every argument list the services build: none skips hooks (`--no-verify`, `-n` for commit), and `git clean`
    /// never removes ignored files, directories or nested repositories.
    @Test func noForbiddenArguments() throws {
        #expect(Set(CLIGitIndexService.cleanArguments).isDisjoint(with: ["-x", "-X", "-d", "-ff"]))
        let built: [[String]] = try [
            CLIGitBranchService.branchListArguments, CLIGitBranchService.stashArguments,
            [CLIGitBranchService.switchSubcommand, CLIGitBranchService.noGuessOption, CLIGitBranchService.createOption],
            SwitchConflictFinder.statusArguments, SwitchConflictFinder.diffArguments,
            SwitchConflictFinder.lsTreeArguments,
            CLIGitDiffService.arguments(for: GitDiffRequest(path: GitRepositoryPath("p"), source: .staged)),
            CLIGitDiffService.arguments(for: GitDiffRequest(path: GitRepositoryPath("p"), source: .untracked)),
            CLIGitIndexService.cleanArguments, CLIGitIndexService.removeCachedAllArguments,
            CLIGitIndexService.restoreStagedAllArguments, CLIGitIndexService.addAllArguments,
            CLIGitCommitService.messageFromStandardInputArguments, CLIGitCommitService.stagedChangesArguments,
            [CLIGitCommitService.amendOption], GitCommandRunner.globalOptions,
        ]
        let forbidden: Set = ["--no-verify", "-n", "fetch", "pull"]
        for arguments in built {
            #expect(Set(arguments).isDisjoint(with: forbidden), "\(arguments)")
        }
    }

    @Test func gitNotFoundRunsNothing() async throws {
        let runner = FakeProcessRunner(outcomes: [])
        let service = CLIGitCommitService(
            runner: runner, locator: FakeExecutableLocator(location: nil), environment: FakeGit.environment,
            loggerFactory: FakeGit.loggerFactory
        )

        await #expect(throws: GitError.gitNotFound) {
            _ = try await service.commit(message: "m", amend: false, in: FakeGit.root)
        }
        #expect(await runner.calls.isEmpty)
    }

    @Test func lastCommitIsOneReadOnlyLogCall() async throws {
        let record = "\(Expected.oid)\0abcdef0\0subject\0subject\n\0"
        let runner = FakeProcessRunner(outcomes: [FakeGit.probeSuccess, Expected.found, Expected.exit(0, record)])

        let last = try await FakeGit.commitService(runner).lastCommit(in: FakeGit.root)

        #expect(last?.message == "subject")
        #expect(await runner.calls == [
            Expected.probe,
            Expected.verify("HEAD"),
            Expected.call(
                [
                    "log", "-1", "-z", "--no-show-signature", "--no-color", "--encoding=UTF-8",
                    "--format=%H%x00%h%x00%s%x00%B", "HEAD", "--",
                ],
                timeout: GitKitTiming.refQueryTimeout
            ),
        ])
    }

    @Test func identityReadsBothVariablesAndStopsAtTheFirstMissingOne() async throws {
        let complete = FakeProcessRunner(outcomes: [Expected.exit(0), Expected.exit(0)])
        #expect(try await FakeGit.commitService(complete).isIdentityConfigured(in: ExpectedGitCall.rootDirectory))
        #expect(await complete.calls == [
            Expected.call(["var", "GIT_COMMITTER_IDENT"], timeout: GitKitTiming.refQueryTimeout),
            Expected.call(["var", "GIT_AUTHOR_IDENT"], timeout: GitKitTiming.refQueryTimeout),
        ])
        let missing = FakeProcessRunner(outcomes: [Expected.exit(128)])
        #expect(try await !FakeGit.commitService(missing).isIdentityConfigured(in: ExpectedGitCall.rootDirectory))
        #expect(await missing.calls.count == 1)
    }

    @Test func anIdentityCheckThatDoesNotFinishIsAnError() async throws {
        let runner = FakeProcessRunner(outcomes: [Expected.exit(2)])
        await #expect(throws: GitError.commandFailed(exitCode: 2)) {
            _ = try await FakeGit.commitService(runner).isIdentityConfigured(in: ExpectedGitCall.rootDirectory)
        }
    }
}
