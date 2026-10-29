import CoreKit
@testable import Kite
import Testing

struct GitChangeStatusTests {
    private typealias Factory = GitStatusFactory

    @Test(arguments: [
        (GitChangeStatus.modified, "M"),
        (.added, "A"),
        (.deleted, "D"),
        (.renamed, "R"),
        (.copied, "C"),
        (.typeChanged, "T"),
        (.untracked, "U"),
        (.conflicted, "!"),
    ])
    func badgeLetter(status: GitChangeStatus, letter: String) {
        #expect(status.badgeLetter == letter)
    }

    @Test(arguments: [
        (GitChangeStatus.modified, ColorAssetName.statusModifiedBadge, ColorAssetName.statusModifiedText),
        (.added, .statusAddedBadge, .statusAddedText),
        (.deleted, .statusDeletedBadge, .statusDeletedText),
        (.renamed, .statusRenamedBadge, .statusRenamedText),
        (.copied, .statusCopiedBadge, .statusCopiedText),
        (.typeChanged, .statusTypeChangedBadge, .statusTypeChangedText),
        (.untracked, .statusUntrackedBadge, .statusUntrackedText),
        (.conflicted, .statusConflictedBadge, .statusConflictedText),
    ])
    func badgeColors(status: GitChangeStatus, background: ColorAssetName, text: ColorAssetName) {
        #expect(status.badgeBackgroundAsset == background)
        #expect(status.badgeTextAsset == text)
    }

    @Test func everyStatusHasItsOwnLetterColorsAndLabel() {
        let all = GitChangeStatus.allCases
        #expect(all.count == 8)
        #expect(Set(all.map(\.badgeLetter)).count == all.count)
        #expect(Set(all.map(\.badgeBackgroundAsset)).count == all.count)
        #expect(Set(all.map(\.badgeTextAsset)).count == all.count)
        #expect(Set(all.map(\.label)).count == all.count)
        #expect(all.allSatisfy { !$0.label.hasPrefix("git.status.") })
    }

    @Test(arguments: [
        (GitFileStatus.modified, GitChangeStatus.modified),
        (.added, .added),
        (.deleted, .deleted),
        (.renamed, .renamed),
        (.copied, .copied),
        (.typeChanged, .typeChanged),
        (.untracked, .untracked),
        (.updatedButUnmerged, .conflicted),
        (.unmodified, .modified),
        (.ignored, .modified),
    ])
    func fileStatusMapping(fileStatus: GitFileStatus, expected: GitChangeStatus) {
        #expect(GitChangeStatus(fileStatus: fileStatus) == expected)
    }

    @Test func sectionPicksTheSideOfTheChange() {
        let change = Factory.change("both.swift", index: .added, worktree: .deleted)
        #expect(GitChangeStatus(change: change, section: .staged) == .added)
        #expect(GitChangeStatus(change: change, section: .unstaged) == .deleted)
        #expect(GitChangeStatus(change: change, section: .conflicted) == .conflicted)
        #expect(GitChangeStatus(change: Factory.change("new.txt", kind: .untracked), section: .untracked) == .untracked)
    }

    @Test func changeRowCarriesItsBadgeStatus() {
        let rename = Factory.change("new.swift", index: .renamed, kind: .renamedOrCopied, originalPath: "old.swift")
        let row = GitChangeRow(change: rename, section: .staged)
        #expect(row.status == .renamed)
        #expect(row.displayPath.contains("old.swift"))
        #expect(row.displayPath.contains("new.swift"))
    }
}
