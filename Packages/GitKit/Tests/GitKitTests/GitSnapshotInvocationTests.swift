import CoreKit
import Foundation
@testable import GitKit
import Testing

/// Exact git calls of `CLIGitSnapshotService` and of `CLIGitDiffService` with `.trees` (fake runner). The snapshot
/// tests use a real temp folder as the repository root, because untracked files are `lstat`ed.
struct GitSnapshotInvocationTests {
    private typealias Expected = ExpectedGitCall
    private static let tree = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
    private static let otherTree = "0123456789abcdef0123456789abcdef01234567"

    /// A temp folder with `repo/` (holding the untracked files) and the base for temporary index folders.
    private struct Folder {
        let base: URL
        let root: URL
        let temporaryBase: URL

        init() throws {
            base = FileManager.default.temporaryDirectory
                .appendingPathComponent("GitSnapshotInvocation-\(UUID().uuidString)", isDirectory: true)
            root = base.appendingPathComponent("repo", isDirectory: true)
            temporaryBase = base.appendingPathComponent("temp", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            try Data("x\n".utf8).write(to: root.appendingPathComponent("a b.txt"))
        }

        var probe: Result<ProcessResult, ProcessError> {
            let gitDirectory = root.appendingPathComponent(".git").path
            let lines = [root.path, "\(gitDirectory)/MERGE_HEAD", "\(gitDirectory)/rebase-merge"]
                + ["\(gitDirectory)/rebase-apply"]
            return .success(FakeGit.result(.exited(0), stdout: lines.map { $0 + "\n" }.joined()))
        }

        func call(
            _ arguments: [String], timeout: Duration, write: Bool = false, literal: Bool = false,
            index: String? = nil, standardInput: Data? = nil
        ) -> FakeProcessRunner.Call {
            var environment = write ? Expected.writeEnvironment : Expected.readEnvironment
            environment["GIT_INDEX_FILE"] = index
            return FakeProcessRunner.Call(
                executable: FakeGit.executable,
                arguments: GitCommandRunner.globalOptions + (literal ? ["--literal-pathspecs"] : []) + arguments,
                environment: environment, currentDirectory: URL(fileURLWithPath: root.path, isDirectory: true),
                standardInput: standardInput, timeout: timeout
            )
        }

        func remove() {
            // `try?`: cleanup failure must not mask the test result; the OS purges temp dirs.
            try? FileManager.default.removeItem(at: base)
        }
    }

    @Test func snapshotCalls() async throws {
        let folder = try Folder()
        defer { folder.remove() }
        let missingIndex = folder.root.appendingPathComponent(".git/index").path
        let runner = FakeProcessRunner(outcomes: [
            folder.probe, Expected.exit(0, missingIndex + "\n"),
        ] + FakeGit.noFilterOverrides + [
            Expected.exit(0),
            Expected.exit(0, "a b.txt\u{0}nested/\u{0}vanished.txt\u{0}"), Expected.exit(0),
            Expected.exit(0, Self.tree + "\n"),
        ])

        let snapshot = try await FakeGit.snapshotService(runner, temporaryBase: folder.temporaryBase)
            .snapshot(of: folder.root)

        #expect(try snapshot == GitSnapshot(tree: GitTreeID(hex: Self.tree), excluded: [
            GitSnapshotExclusion(path: GitRepositoryPath("nested/"), reason: .nestedRepository),
            GitSnapshotExclusion(path: GitRepositoryPath("vanished.txt"), reason: .vanished),
        ]))
        let calls = await runner.calls
        let index = try #require(calls.count > 4 ? calls[4].environment["GIT_INDEX_FILE"] : nil)
        #expect(index.hasPrefix(folder.temporaryBase.path + "/KiteGitSnapshot-"))
        #expect(index.hasSuffix("/index"))
        #expect(calls == [
            folder.call(Expected.probeArguments, timeout: GitKitTiming.repositoryProbeTimeout),
            folder.call(
                ["rev-parse", "--path-format=absolute", "--git-path", "index"],
                timeout: GitKitTiming.repositoryProbeTimeout
            ),
            folder.call(
                ["config"] + RepositoryFilterGuard.filterKeysArguments, timeout: GitKitTiming.configTimeout
            ),
            folder.call(["ls-files", "-z", "--stage"], timeout: GitKitTiming.lsFilesTimeout),
            folder.call(
                ["add", "-u"], timeout: GitKitTiming.snapshotAddTimeout, write: true, literal: true, index: index
            ),
            folder.call(
                ["ls-files", "-z", "--others", "--exclude-standard"], timeout: GitKitTiming.lsFilesTimeout, index: index
            ),
            folder.call(
                ["add", "--pathspec-from-file=-", "--pathspec-file-nul"], timeout: GitKitTiming.snapshotAddTimeout,
                write: true, literal: true, index: index, standardInput: Data("a b.txt\u{0}".utf8)
            ),
            folder.call(["write-tree"], timeout: GitKitTiming.snapshotWriteTreeTimeout, write: true, index: index),
        ])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.temporaryBase.path).isEmpty)
    }

    @Test func changesCallsDiffTreeWithoutTheIndexAndSkipsAnEmptyAdd() async throws {
        let folder = try Folder()
        defer { folder.remove() }
        let runner = FakeProcessRunner(outcomes: [
            folder.probe, Expected.exit(0, "/does/not/exist/index\n"),
        ] + FakeGit.noFilterOverrides + [
            Expected.exit(0), Expected.exit(0), Expected.exit(0, Self.tree + "\n"),
            Expected.exit(0, "M\u{0}a b.txt\u{0}"),
        ])
        let baseline = try GitTreeID(hex: Self.otherTree)

        let changes = try await FakeGit.snapshotService(runner, temporaryBase: folder.temporaryBase)
            .changes(since: baseline, in: folder.root)

        #expect(changes.changes == [GitSessionChange(path: GitRepositoryPath("a b.txt"), kind: .modified)])
        let calls = await runner.calls
        #expect(calls.map { Array($0.arguments.dropFirst(GitCommandRunner.globalOptions.count)) }.map(\.first) == [
            "rev-parse", "rev-parse", "config", "ls-files", "--literal-pathspecs", "ls-files", "write-tree",
            "diff-tree",
        ])
        #expect(calls.last == folder.call(
            ["diff-tree", "-r", "-z", "--name-status", "--find-renames", "--no-ext-diff", Self.otherTree, Self.tree],
            timeout: GitKitTiming.sessionDiffTreeTimeout
        ))
    }

    @Test func badWriteTreeOutputIsAParseFailure() async throws {
        let folder = try Folder()
        defer { folder.remove() }
        for output in ["", "\(Self.tree)", "\(Self.tree.uppercased())\n", "\(Self.tree)\n\(Self.tree)\n", "abc\n"] {
            let runner = FakeProcessRunner(outcomes: [
                folder.probe, Expected.exit(0, "/does/not/exist/index\n"),
            ] + FakeGit.noFilterOverrides + [Expected.exit(0), Expected.exit(0), Expected.exit(0, output)])
            let service = FakeGit.snapshotService(runner, temporaryBase: folder.temporaryBase)
            do {
                _ = try await service.snapshot(of: folder.root)
                Issue.record("\(output.debugDescription): expected parseFailed, nothing was thrown")
            } catch {
                guard case .parseFailed = error else {
                    Issue.record("\(output.debugDescription): expected parseFailed, got \(error)")
                    continue
                }
            }
        }
    }

    /// probe, index path, the filter guard (nothing found), `add -u`, then one listing + untracked add per attempt.
    private static func outcomes(
        _ folder: Folder, addExits: [Int32], tree: String? = nil
    ) -> [Result<ProcessResult, ProcessError>] {
        var outcomes = [folder.probe, Expected.exit(0, "/does/not/exist/index\n")] + FakeGit.noFilterOverrides
            + [Expected.exit(0)]
        for code in addExits {
            outcomes += [Expected.exit(0, "a b.txt\u{0}"), Expected.exit(code)]
        }
        if let tree {
            outcomes.append(Expected.exit(0, tree + "\n"))
        }
        return outcomes
    }

    private static func subcommands(_ calls: [FakeProcessRunner.Call]) -> [String] {
        calls.compactMap { $0.arguments.dropFirst(GitCommandRunner.globalOptions.count).first { !$0.hasPrefix("--") } }
    }

    @Test func untrackedAddIsRetriedOnceAfterAFailure() async throws {
        let folder = try Folder()
        defer { folder.remove() }
        let runner = FakeProcessRunner(outcomes: Self.outcomes(folder, addExits: [128, 0], tree: Self.tree))

        let snapshot = try await FakeGit.snapshotService(runner, temporaryBase: folder.temporaryBase)
            .snapshot(of: folder.root)

        #expect(try snapshot.tree == GitTreeID(hex: Self.tree))
        #expect(await Self.subcommands(runner.calls) == [
            "rev-parse", "rev-parse", "config", "ls-files", "add", "ls-files", "add", "ls-files", "add", "write-tree",
        ])
    }

    @Test func untrackedAddFailingTwiceThrows() async throws {
        let folder = try Folder()
        defer { folder.remove() }
        let runner = FakeProcessRunner(outcomes: Self.outcomes(folder, addExits: [128, 128]))

        await #expect(throws: GitError.commandFailed(exitCode: 128)) {
            try await FakeGit.snapshotService(runner, temporaryBase: folder.temporaryBase).snapshot(of: folder.root)
        }
        #expect(await Self.subcommands(runner.calls) == [
            "rev-parse", "rev-parse", "config", "ls-files", "add", "ls-files", "add", "ls-files", "add",
        ])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.temporaryBase.path).isEmpty)
    }

    @Test func treeDiffCallsSkipTheUnmergedQuery() async throws {
        let runner = FakeProcessRunner(outcomes: [
            FakeGit.probeSuccess, Expected.exit(0),
            FakeGit.probeSuccess, Expected.exit(0, "12\n"), Expected.exit(128),
        ])
        let service = FakeGit.diffService(runner)
        let request = try GitDiffRequest(
            path: GitRepositoryPath("new"), originalPath: GitRepositoryPath("old"),
            source: .trees(old: GitTreeID(hex: Self.otherTree), new: GitTreeID(hex: Self.tree))
        )

        #expect(try await service.diff(request, in: FakeGit.root) == .noChanges)
        #expect(try await service.sizes(request, in: FakeGit.root) == GitDiffSizes(old: 12, new: nil))

        let options = ["--no-color", "--no-ext-diff", "--no-textconv", "--find-renames", "--submodule=short"]
        #expect(await runner.calls == [
            Expected.probe,
            Expected.call(
                ["diff"] + options + [Self.otherTree, Self.tree, "--", "new", "old"],
                timeout: GitKitTiming.diffTimeout, literal: true
            ),
            Expected.probe,
            Expected.call(["cat-file", "-s", "\(Self.otherTree):old"], timeout: GitKitTiming.unmergedQueryTimeout),
            Expected.call(["cat-file", "-s", "\(Self.tree):new"], timeout: GitKitTiming.unmergedQueryTimeout),
        ])
    }
}
