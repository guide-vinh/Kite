import CoreKit
import GitKit
import Testing

struct GitStatusParserChangeTests {
    private let parser = GitStatusParser()
    private typealias Fixture = PorcelainFixture

    private func change(
        _ path: String,
        _ index: GitFileStatus,
        _ worktree: GitFileStatus,
        kind: GitChangeKind = .ordinary,
        originalPath: String? = nil,
        isSubmodule: Bool = false
    ) -> GitFileChange {
        GitFileChange(
            path: path, originalPath: originalPath, indexStatus: index,
            worktreeStatus: worktree, kind: kind, isSubmodule: isSubmodule
        )
    }

    /// `touch notes.txt && git status --porcelain=v2 -z --branch`
    @Test func untrackedFile() throws {
        let status = try parser.parse(Fixture.data(Fixture.mainHeaders + ["? notes.txt"]))
        #expect(status.changes == [change("notes.txt", .untracked, .untracked, kind: .untracked)])
        #expect(status.untracked == status.changes)
    }

    /// Edit a.txt, `git add a.txt`, edit it again: `git status --porcelain=v2 -z --branch`
    @Test func stagedAndUnstagedSameFile() throws {
        let status = try parser.parse(Fixture.data(Fixture.mainHeaders + [Fixture.ordinary("MM", "a.txt")]))
        let expected = change("a.txt", .modified, .modified)
        #expect(status.changes == [expected])
        #expect(status.staged == [expected])
        #expect(status.unstaged == [expected])
    }

    /// `git mv old.txt new.txt && git status --porcelain=v2 -z --branch`
    @Test func renameHasOriginalPath() throws {
        let entries = Fixture.mainHeaders + [Fixture.renamed("R.", score: "R100", "new.txt"), "old.txt"]
        let status = try parser.parse(Fixture.data(entries))
        let expected = change("new.txt", .renamed, .unmodified, kind: .renamedOrCopied, originalPath: "old.txt")
        #expect(status.changes == [expected])
        #expect(status.staged == [expected])
        #expect(status.unstaged.isEmpty)
    }

    /// `git mv "old dir/my file.txt" "new dir/your file.txt" && git status --porcelain=v2 -z --branch`
    @Test func renameWithSpacesInBothPaths() throws {
        let record = Fixture.renamed("R.", score: "R100", "new dir/your file.txt")
        let status = try parser.parse(Fixture.data([record, "old dir/my file.txt"]))
        let expected = change(
            "new dir/your file.txt", .renamed, .unmodified,
            kind: .renamedOrCopied, originalPath: "old dir/my file.txt"
        )
        #expect(status.changes == [expected])
    }

    /// `cp a.txt b.txt && git add b.txt` with `status.renames=copies`: `git status --porcelain=v2 -z`
    @Test func copyWithPartialScore() throws {
        let status = try parser.parse(Fixture.data([Fixture.renamed("C.", score: "C75", "b.txt"), "a.txt"]))
        #expect(status.changes == [change(
            "b.txt",
            .copied,
            .unmodified,
            kind: .renamedOrCopied,
            originalPath: "a.txt"
        )])
    }

    /// Based on `git mv a.txt b.txt && git status --porcelain=v2 -z` (prints `R100`), with the score
    /// hand-edited to the bounds of git's 0...100 similarity percentage.
    @Test(arguments: ["R0", "C100"])
    func renameScoreBounds(_ score: String) throws {
        let status = try parser.parse(Fixture.data([Fixture.renamed("R.", score: score, "b.txt"), "a.txt"]))
        #expect(status.changes == [change(
            "b.txt",
            .renamed,
            .unmodified,
            kind: .renamedOrCopied,
            originalPath: "a.txt"
        )])
    }

    /// `git rm gone.txt` (staged delete) and
    /// `rm lost.txt` (unstaged delete): `git status --porcelain=v2 -z --branch`
    @Test func deletedStagedAndUnstaged() throws {
        let entries = Fixture.mainHeaders + [Fixture.ordinary("D.", "gone.txt"), Fixture.ordinary(".D", "lost.txt")]
        let status = try parser.parse(Fixture.data(entries))
        let gone = change("gone.txt", .deleted, .unmodified)
        let lost = change("lost.txt", .unmodified, .deleted)
        #expect(status.changes == [gone, lost])
        #expect(status.staged == [gone])
        #expect(status.unstaged == [lost])
    }

    /// Both branches edit both.txt, both add added.txt, then `git merge other` conflicts:
    /// `git status --porcelain=v2 -z --branch`
    @Test func conflictsAreOnlyInConflicted() throws {
        let entries = Fixture.mainHeaders + [Fixture.unmerged("UU", "both.txt"), Fixture.unmerged("AA", "added.txt")]
        let status = try parser.parse(Fixture.data(entries))
        let both = change("both.txt", .updatedButUnmerged, .updatedButUnmerged, kind: .unmerged)
        let added = change("added.txt", .added, .added, kind: .unmerged)
        #expect(status.changes == [both, added])
        #expect(status.conflicted == [both, added])
        #expect(status.staged.isEmpty)
        #expect(status.unstaged.isEmpty)
        #expect(status.untracked.isEmpty)
    }

    /// `git submodule add ../lib lib`, then a new commit inside lib, plus an edit of a.txt:
    /// `git status --porcelain=v2 -z --branch`
    @Test func submoduleFlag() throws {
        let submodule = "1 .M S.M. 160000 160000 160000 \(Fixture.oid) \(Fixture.oid) lib"
        let entries = Fixture.mainHeaders + [submodule, Fixture.ordinary(".M", "a.txt")]
        let status = try parser.parse(Fixture.data(entries))
        #expect(status.changes == [
            change("lib", .unmodified, .modified, isSubmodule: true),
            change("a.txt", .unmodified, .modified, isSubmodule: false),
        ])
    }

    /// `echo build/ > .gitignore && mkdir build && touch build/out.o`:
    /// `git status --porcelain=v2 -z --branch --ignored`
    @Test func ignoredRecordIsInNoGroup() throws {
        let status = try parser.parse(Fixture.data(Fixture.mainHeaders + ["! build/"]))
        #expect(status.changes == [change("build/", .ignored, .ignored, kind: .ignored)])
        #expect(status.staged.isEmpty)
        #expect(status.unstaged.isEmpty)
        #expect(status.untracked.isEmpty)
        #expect(status.conflicted.isEmpty)
    }

    /// Type change: `rm link && echo x > link` where link was a symlink: `git status --porcelain=v2 -z`
    @Test func typeChanged() throws {
        let status = try parser.parse(Fixture.data([Fixture.ordinary(".T", "link")]))
        #expect(status.changes == [change("link", .unmodified, .typeChanged)])
    }
}
