import CoreKit
import Foundation
@testable import Kite
import Testing

struct GitStatusPresentationTests {
    private typealias Factory = GitStatusFactory

    @Test func sectionsAreGroupedAndOrdered() throws {
        let presentation = GitStatusPresentation(status: Factory.status(changes: [
            Factory.change("untracked.txt", kind: .untracked),
            Factory.change("both.swift", index: .modified, worktree: .modified),
            Factory.change("new name.swift", index: .renamed, kind: .renamedOrCopied, originalPath: "old name.swift"),
            Factory.change(
                "conflict.swift",
                index: .updatedButUnmerged,
                worktree: .updatedButUnmerged,
                kind: .unmerged
            ),
            Factory.change("edited.swift", worktree: .deleted),
            Factory.change("ignored.log", kind: .ignored),
        ]))
        #expect(presentation.sections.map(\.kind) == [.conflicted, .staged, .unstaged, .untracked])
        let paths = presentation.sections.map { $0.rows.map(\.path) }
        #expect(paths == [
            ["conflict.swift"],
            ["both.swift", "new name.swift"],
            ["both.swift", "edited.swift"],
            ["untracked.txt"],
        ])
        let rename = try #require(presentation.sections[1].rows.last)
        #expect(rename.displayPath.contains("old name.swift"))
        #expect(rename.displayPath.contains("new name.swift"))
        #expect(rename.displayPath != "new name.swift")
        #expect(rename.status == .renamed)
        #expect(presentation.sections[2].rows.last?.status == .deleted)
        #expect(presentation.changedFileCount == 5)
        #expect(!presentation.isClean)
        #expect(Set(presentation.sections.map { $0.kind.title(locale: Locale(identifier: "en")) }).count == 4)
    }

    /// Renames (staged and modified), a conflict, untracked files, a submodule on both sides and a rename whose source
    /// is now an untracked file: only files listed in two sections are listed twice, and they count once.
    @Test func everyKindOfChangeCountsOncePerFile() {
        let status = Factory.status(changes: [
            Factory.change(
                "b.swift", index: .renamed, worktree: .modified, kind: .renamedOrCopied, originalPath: "a.swift"
            ),
            Factory.change("a.swift", kind: .untracked),
            Factory.change("c.swift", index: .updatedButUnmerged, worktree: .updatedButUnmerged, kind: .unmerged),
            Factory.change("Vendor/Lib", index: .modified, worktree: .modified, isSubmodule: true),
            Factory.change("d.swift", index: .added),
            Factory.change("e.txt", kind: .untracked),
        ])
        let presentation = GitStatusPresentation(status: status)
        #expect(presentation.sections.flatMap(\.rows).count == 8, "b.swift and Vendor/Lib are in Staged and in Changes")
        #expect(presentation.changedFileCount == 6)
        #expect(ProjectRailSnapshot(gitState: .ready(presentation)).changedFileCount == 6)
    }

    @Test func statusLabelsAreLocalizedAndDistinct() {
        let labels = GitChangeStatus.allCases.map { $0.label(locale: Locale(identifier: "en")) }
        #expect(Set(labels).count == GitChangeStatus.allCases.count)
        #expect(labels.allSatisfy { !$0.hasPrefix("git.status.") })
    }

    @Test func rowSplitsFileNameAndFolder() {
        let row = GitChangeRow(change: Factory.change("App/Views/Badge.swift", worktree: .modified), section: .unstaged)
        #expect(row.fileName == "Badge.swift")
        #expect(row.directory == "App/Views")
        #expect(row.displayPath == "App/Views/Badge.swift")
    }

    @Test(arguments: [true, false])
    func rowCarriesTheSubmoduleFlag(isSubmodule: Bool) {
        let change = Factory.change("Vendor/Lib", worktree: .modified, isSubmodule: isSubmodule)
        let row = GitChangeRow(change: change, section: .unstaged)
        #expect(row.isSubmodule == isSubmodule)
        let presentation = GitStatusPresentation(status: Factory.status(changes: [change]))
        #expect(presentation.sections.flatMap(\.rows).map(\.isSubmodule) == [isSubmodule])
    }

    @Test func rowAtTheRepositoryRootHasNoFolder() {
        let row = GitChangeRow(change: Factory.change("README.md", kind: .untracked), section: .untracked)
        #expect(row.fileName == "README.md")
        #expect(row.directory == "")
    }

    @Test func renameWithinAFolderShowsBothNamesAndTheFolder() {
        let row = GitChangeRow(
            change: Factory.change(
                "Sources/Logger.swift", index: .renamed, kind: .renamedOrCopied, originalPath: "Sources/Log.swift"
            ),
            section: .staged
        )
        #expect(row.fileName.hasPrefix("Log.swift"))
        #expect(row.fileName.hasSuffix("Logger.swift"))
        #expect(!row.fileName.contains("Sources"))
        #expect(row.directory == "Sources")
        #expect(row.displayPath.contains("Sources/Log.swift"))
    }

    @Test func moveBetweenFoldersShowsBothFullPaths() {
        let row = GitChangeRow(
            change: Factory.change(
                "new/Log.swift",
                index: .renamed,
                kind: .renamedOrCopied,
                originalPath: "old/Log.swift"
            ),
            section: .staged
        )
        #expect(row.fileName == row.displayPath)
        #expect(row.fileName.contains("old/Log.swift"))
        #expect(row.fileName.contains("new/Log.swift"))
        #expect(row.directory == "")
    }

    @Test func operationIsKeptForTheBannerGlyph() {
        #expect(GitStatusPresentation(status: Factory.status(operation: .merging)).operation == .merging)
        #expect(GitStatusPresentation(status: Factory.status(operation: .rebasing)).operation == .rebasing)
        #expect(GitStatusPresentation(status: Factory.status()).operation == .none)
    }

    @Test func branchWithUpstreamShowsAheadBehind() {
        let presentation = GitStatusPresentation(status: Factory.status(aheadBehind: GitAheadBehind(
            ahead: 3,
            behind: 12
        )))
        #expect(presentation.head == .branch(name: "main"))
        #expect(presentation.aheadBehind == GitAheadBehind(ahead: 3, behind: 12))
        #expect(presentation.isClean)
        #expect(presentation.operation == .none)
    }

    @Test func branchWithoutUpstreamHasNoAheadBehind() {
        let presentation = GitStatusPresentation(status: Factory.status())
        #expect(presentation.aheadBehind == nil)
    }

    @Test func detachedHeadShowsShortObjectID() {
        let oid = "fedcba9876543210fedcba9876543210fedcba98"
        let presentation = GitStatusPresentation(status: Factory.status(head: .detached(oid: oid)))
        let short = String(oid.prefix(Limits.shortObjectIDLength))
        let title = presentation.head.title()
        #expect(title.contains(short))
        #expect(!title.contains(String(oid.prefix(Limits.shortObjectIDLength + 1))))
        #expect(title != short)
    }

    @Test func unbornBranchSaysNoCommitsYet() {
        let presentation = GitStatusPresentation(status: Factory.status(head: .unborn(name: "trunk")))
        let title = presentation.head.title()
        #expect(title.contains("trunk"))
        #expect(title != "trunk")
        #expect(!title.contains("git.head"))
    }

    @Test func mergeAndRebaseAreCarried() {
        #expect(GitStatusPresentation(status: Factory.status(operation: .merging)).operation == .merging)
        #expect(GitStatusPresentation(status: Factory.status(operation: .rebasing)).operation == .rebasing)
    }
}
