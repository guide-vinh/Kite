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
        #expect(Set(presentation.sections.map(\.title)).count == 4)
    }

    @Test func statusLabelsAreLocalizedAndDistinct() {
        let labels = GitChangeStatus.allCases.map(\.label)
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

    @Test func branchWithUpstreamShowsAheadBehind() throws {
        let presentation = GitStatusPresentation(status: Factory.status(aheadBehind: GitAheadBehind(
            ahead: 3,
            behind: 12
        )))
        #expect(presentation.headTitle == "main")
        #expect(presentation.aheadBehind == GitAheadBehind(ahead: 3, behind: 12))
        let text = try #require(presentation.aheadBehindText)
        #expect(text.contains("3"))
        #expect(text.contains("12"))
        #expect(presentation.isClean)
        #expect(presentation.operationNotice == nil)
    }

    @Test func branchWithoutUpstreamHasNoAheadBehind() {
        let presentation = GitStatusPresentation(status: Factory.status())
        #expect(presentation.aheadBehind == nil)
        #expect(presentation.aheadBehindText == nil)
    }

    @Test func detachedHeadShowsShortObjectID() {
        let oid = "fedcba9876543210fedcba9876543210fedcba98"
        let presentation = GitStatusPresentation(status: Factory.status(head: .detached(oid: oid)))
        let short = String(oid.prefix(Limits.shortObjectIDLength))
        #expect(presentation.headTitle.contains(short))
        #expect(!presentation.headTitle.contains(String(oid.prefix(Limits.shortObjectIDLength + 1))))
        #expect(presentation.headTitle != short)
    }

    @Test func unbornBranchSaysNoCommitsYet() {
        let presentation = GitStatusPresentation(status: Factory.status(head: .unborn(name: "trunk")))
        #expect(presentation.headTitle.contains("trunk"))
        #expect(presentation.headTitle != "trunk")
        #expect(!presentation.headTitle.contains("git.head"))
    }

    @Test func mergeAndRebaseShowDistinctNotices() throws {
        let merging = try #require(GitStatusPresentation(status: Factory.status(operation: .merging)).operationNotice)
        let rebasing = try #require(GitStatusPresentation(status: Factory.status(operation: .rebasing)).operationNotice)
        #expect(merging != rebasing)
        #expect(!merging.hasPrefix("git.operation"))
        #expect(!rebasing.hasPrefix("git.operation"))
    }
}
