import CoreKit
import Foundation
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

    /// Floating Glass spec §9 / §15 Q5: the letters are bare (M in `StatusModifiedText`); only a conflict keeps a
    /// plate.
    @Test(arguments: [
        (GitChangeStatus.modified, ColorAssetName?.none, ColorAssetName.statusModifiedText),
        (.added, nil, .statusAddedText),
        (.deleted, nil, .statusDeletedText),
        (.renamed, nil, .statusRenamedText),
        (.copied, nil, .statusCopiedText),
        (.typeChanged, nil, .statusTypeChangedText),
        (.untracked, nil, .statusUntrackedText),
        (.conflicted, .statusConflictedBadge, .statusConflictedText),
    ])
    func letterColors(status: GitChangeStatus, plate: ColorAssetName?, text: ColorAssetName) {
        #expect(status.letterPlateAsset == plate)
        #expect(status.badgeTextAsset == text)
    }

    @Test func everyStatusHasItsOwnLetterColorsAndLabel() {
        let all = GitChangeStatus.allCases
        #expect(all.count == 8)
        #expect(Set(all.map(\.badgeLetter)).count == all.count)
        #expect(Set(all.map(\.badgeTextAsset)).count == all.count)
        let labels = all.map { $0.label(locale: Locale(identifier: "en")) }
        #expect(Set(labels).count == all.count)
        #expect(labels.allSatisfy { !$0.hasPrefix("git.status.") })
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
