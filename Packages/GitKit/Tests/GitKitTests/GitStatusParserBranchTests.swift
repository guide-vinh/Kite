import CoreKit
import Foundation
import GitKit
import Testing

struct GitStatusParserBranchTests {
    private let parser = GitStatusParser()
    private typealias Fixture = PorcelainFixture

    /// Repo with one commit on `main`, no changes, no upstream:
    /// `git init && git commit --allow-empty -m init && git status --porcelain=v2 -z --branch`
    @Test func cleanRepoHasBranchAndNoChanges() throws {
        let status = try parser.parse(Fixture.data(Fixture.mainHeaders))
        let head = GitHead.branch(name: "main", oid: Fixture.oid)
        #expect(status == GitStatus(branch: GitBranchInfo(head: head, upstream: nil, aheadBehind: nil), changes: []))
    }

    /// Same repo after `git checkout --detach`:
    /// `git status --porcelain=v2 -z --branch`
    @Test func detachedHead() throws {
        let data = Fixture.data(["# branch.oid \(Fixture.oid)", "# branch.head (detached)"])
        let status = try parser.parse(data)
        #expect(status.branch == GitBranchInfo(head: .detached(oid: Fixture.oid), upstream: nil, aheadBehind: nil))
    }

    /// Fresh repo, no commits: `git init -b main && touch new.txt staged.txt && git add staged.txt`
    /// then `git status --porcelain=v2 -z --branch`
    @Test func noCommitsYetIsUnborn() throws {
        let staged = "1 A. N... 000000 100644 100644 \(Fixture.zeroOid) \(Fixture.oid) staged.txt"
        let data = Fixture.data(["# branch.oid (initial)", "# branch.head main", staged, "? new.txt"])
        let status = try parser.parse(data)
        let expected = GitStatus(
            branch: GitBranchInfo(head: .unborn(name: "main"), upstream: nil, aheadBehind: nil),
            changes: [
                GitFileChange(
                    path: "staged.txt", originalPath: nil, indexStatus: .added,
                    worktreeStatus: .unmodified, kind: .ordinary, isSubmodule: false
                ),
                GitFileChange(
                    path: "new.txt", originalPath: nil, indexStatus: .untracked,
                    worktreeStatus: .untracked, kind: .untracked, isSubmodule: false
                ),
            ]
        )
        #expect(status == expected)
    }

    /// Clone with 2 local commits not pushed and 1 new commit fetched from origin:
    /// `git status --porcelain=v2 -z --branch`
    @Test func aheadBehindWithUpstream() throws {
        let data = Fixture.data(Fixture.mainHeaders + ["# branch.upstream origin/main", "# branch.ab +2 -1"])
        let status = try parser.parse(data)
        let expected = GitBranchInfo(
            head: .branch(name: "main", oid: Fixture.oid),
            upstream: "origin/main",
            aheadBehind: GitAheadBehind(ahead: 2, behind: 1)
        )
        #expect(status.branch == expected)
    }

    /// Upstream configured but deleted on the remote (`git push origin --delete main && git fetch --prune`):
    /// git prints `branch.upstream` without `branch.ab`.
    @Test func upstreamGoneHasNoAheadBehind() throws {
        let data = Fixture.data(Fixture.mainHeaders + ["# branch.upstream origin/main"])
        let status = try parser.parse(data)
        #expect(status.branch?.upstream == "origin/main")
        #expect(status.branch?.aheadBehind == nil)
    }

    /// Local branch with no upstream: `git switch -c feature && git status --porcelain=v2 -z --branch`
    @Test func branchWithoutUpstream() throws {
        let data = Fixture.data(["# branch.oid \(Fixture.oid)", "# branch.head feature"])
        let status = try parser.parse(data)
        let expected = GitBranchInfo(head: .branch(name: "feature", oid: Fixture.oid), upstream: nil, aheadBehind: nil)
        #expect(status.branch == expected)
    }

    /// With a stash entry: `git stash push && git status --porcelain=v2 -z --branch --show-stash`
    @Test func unknownHeaderIsIgnored() throws {
        let withStash = try parser.parse(Fixture.data(Fixture.mainHeaders + ["# stash 2"]))
        let without = try parser.parse(Fixture.data(Fixture.mainHeaders))
        #expect(withStash == without)
    }

    /// `git status --porcelain=v2 -z` (no `--branch`) in a clean repo prints nothing.
    @Test func emptyInputHasNoBranchAndNoChanges() throws {
        #expect(try parser.parse(Data()) == GitStatus(branch: nil, changes: []))
    }
}
