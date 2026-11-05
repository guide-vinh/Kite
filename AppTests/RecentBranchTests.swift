import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Round 3 item 5: the Welcome recents' branch lines. The label rule (branch, no commits, detached, not a repository,
/// no branch headers, a failed read), and the view model reading them through a fake `GitService`: once per load,
/// per folder, published together; no service → no lines.
@MainActor
struct RecentBranchTests {
    private static let oid = "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d"
    private static let logger = Logger(subsystem: "kite.tests", category: "RecentBranchTests")
    private static let folders = ["main", "unborn", "detached", "plain", "broken"].map {
        URL(filePath: "/recents/\($0)", directoryHint: .isDirectory)
    }

    private static func status(_ head: GitHead) -> Result<GitRepositoryStatus, GitError> {
        .success(GitStatusFactory.status(head: head))
    }

    @Test func labelRule() {
        #expect(RecentBranch(Self.status(.branch(name: "feature/x", oid: Self.oid)))?.label == "feature/x")
        #expect(RecentBranch(Self.status(.unborn(name: "main")))?.label == "main")
        #expect(RecentBranch(Self.status(.detached(oid: Self.oid)))?.label == "1a2b3c4")
        let noHeaders = GitRepositoryStatus(
            root: GitStatusFactory.root, status: GitStatus(branch: nil, changes: []), operation: .none
        )
        #expect(RecentBranch(.success(noHeaders)) == nil)
        #expect(RecentBranch(.failure(.notARepository)) == nil)
        #expect(RecentBranch(.failure(.commandFailed(exitCode: 128))) == nil)
    }

    @Test func viewModelMapsEachFolderOnce() async {
        let service = FakePerFolderGitService(results: [
            Self.folders[0]: Self.status(.branch(name: "main", oid: Self.oid)),
            Self.folders[1]: Self.status(.unborn(name: "trunk")),
            Self.folders[2]: Self.status(.detached(oid: Self.oid)),
            Self.folders[4]: .failure(.gitNotFound),
        ])
        var made = 0
        let viewModel = RecentBranchesViewModel(makeService: {
            made += 1
            return service
        }, logger: Self.logger)
        await viewModel.load(Self.folders)
        #expect(viewModel.branch(for: Self.folders[0])?.label == "main")
        #expect(viewModel.branch(for: Self.folders[1])?.label == "trunk")
        #expect(viewModel.branch(for: Self.folders[2])?.label == "1a2b3c4")
        #expect(viewModel.branch(for: Self.folders[3]) == nil) // Not a repository.
        #expect(viewModel.branch(for: Self.folders[4]) == nil) // Error.
        #expect(await service.calls == Self.folders)
        // A second appearance reads again (the branch may have changed) but makes no second service.
        await viewModel.load([Self.folders[0]])
        #expect(await service.calls.count == Self.folders.count + 1)
        #expect(made == 1)
        #expect(viewModel.branches.keys.sorted { $0.path() < $1.path() } == [Self.folders[0]])
    }

    @Test func noServiceMeansNoLines() async {
        let viewModel = RecentBranchesViewModel(makeService: { nil }, logger: Self.logger)
        await viewModel.load(Self.folders)
        #expect(viewModel.branches.isEmpty)
    }
}
