import CoreKit
import Darwin
import Foundation
@testable import GitKit
import Testing

/// GITTRUST (security review F2): "Run Without Repository Hooks" really runs none. Real git, a temp repository whose
/// hooks each write a marker file; the same user action through the standard service is the control that shows the
/// hooks do run.
struct GitHooklessActionTests {
    static let hookNames = ["post-index-change", "pre-commit", "post-commit", "post-checkout", "reference-transaction"]

    private struct Fixture {
        let sandbox: GitTestSandbox
        let repository: URL
        let markers: URL

        init(_ sandbox: GitTestSandbox) async throws {
            self.sandbox = sandbox
            repository = try await sandbox.makeRepository("hooked")
            markers = try sandbox.makeDirectory("markers")
            let hooks = repository.appendingPathComponent(".git/hooks", isDirectory: true)
            for name in GitHooklessActionTests.hookNames {
                let marker = markers.appendingPathComponent(name)
                let hook = try sandbox.write(name, "#!/bin/sh\ntouch '\(marker.path)'\nexit 0\n", in: hooks)
                try #require(chmod(hook.path, 0o755) == 0)
            }
        }

        var ran: [String] {
            ((try? FileManager.default.contentsOfDirectory(atPath: markers.path)) ?? []).sorted()
        }
    }

    @Test func stageAndCommitWithoutHooksRunNone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try sandbox.write("README.md", "changed\n", in: fixture.repository)
        let before = try await sandbox.headOid(in: fixture.repository)

        try await sandbox.makeIndexService().withoutRepositoryHooks()
            .stage([GitRepositoryPath("README.md")], in: fixture.repository)
        _ = try await sandbox.makeCommitService().withoutRepositoryHooks()
            .commit(message: "no hooks", amend: false, in: fixture.repository)

        #expect(fixture.ran.isEmpty, "hooks ran: \(fixture.ran)")
        #expect(try await sandbox.headOid(in: fixture.repository) != before)
    }

    @Test func theStandardServiceIsTheControl() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try sandbox.write("README.md", "changed\n", in: fixture.repository)

        try await sandbox.makeIndexService().stage([GitRepositoryPath("README.md")], in: fixture.repository)
        _ = try await sandbox.makeCommitService().commit(message: "hooks", amend: false, in: fixture.repository)

        #expect(fixture.ran.contains("post-index-change"))
        #expect(fixture.ran.contains("pre-commit"))
        #expect(fixture.ran.contains("post-commit"))
    }

    @Test func branchActionsWithoutHooksRunNone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        let branches = sandbox.makeBranchService().withoutRepositoryHooks()

        try await branches.createBranch(named: "feature", switchToIt: true, in: fixture.repository)
        try await branches.switchBranch(to: "main", in: fixture.repository)
        try sandbox.write("README.md", "changed\n", in: fixture.repository)
        _ = try await branches.stashAndSwitch(to: "feature", in: fixture.repository)

        #expect(fixture.ran.isEmpty, "hooks ran: \(fixture.ran)")
        #expect(try await sandbox.gitOutput(["branch", "--show-current"], in: fixture.repository) == "feature\n")
    }

    @Test func worktreeAddAndRemoveWithoutHooksRunNone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        let worktrees = sandbox.makeWorktreeService().withoutRepositoryHooks()

        let added = try await worktrees.addWorktree(branch: "side", in: fixture.repository)
        try await worktrees.removeWorktree(at: added.path, consent: .clean)

        #expect(fixture.ran.isEmpty, "hooks ran: \(fixture.ran)")
        #expect(!FileManager.default.fileExists(atPath: added.path.path))
    }

    @Test func theHooklessRunnerOverridesEvenAUserCall() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let fixture = try await Fixture(sandbox)
        try sandbox.write("README.md", "changed\n", in: fixture.repository)

        // A hookless copy leaves the original service as it was.
        let service = sandbox.makeIndexService()
        _ = service.withoutRepositoryHooks()
        try await service.stage([GitRepositoryPath("README.md")], in: fixture.repository)

        #expect(fixture.ran.contains("post-index-change"))
    }
}
