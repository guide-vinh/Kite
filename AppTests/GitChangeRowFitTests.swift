import CoreGraphics
import CoreKit
import Foundation
@testable import Kite
import Testing

/// The order a Changes row gives way in, as arithmetic (brief 29B round 2 fix 1 F3).
struct GitChangeRowFitTests {
    private typealias Widths = GitChangeRowFit.Widths

    private let row = Widths(name: 100, path: 80, pathFloor: 30, gap: 6, trailingGap: 10)
    private let submodule = Widths(name: 100, path: 80, pathFloor: 30, tag: 50, gap: 6, trailingGap: 10)

    @Test func everythingFitsWhole() {
        let fit = GitChangeRowFit(available: 300, widths: submodule)
        #expect(fit == GitChangeRowFit(name: 100, path: 80, tag: 50))
    }

    @Test func thePathTruncatesFirstDownToItsFloor() {
        #expect(GitChangeRowFit(available: 166, widths: row).path == 60)
        #expect(GitChangeRowFit(available: 136, widths: row) == GitChangeRowFit(name: 100, path: 30, tag: 0))
    }

    @Test func belowItsFloorThePathDropsWhole() {
        #expect(GitChangeRowFit(available: 135, widths: row) == GitChangeRowFit(name: 100, path: 0, tag: 0))
    }

    @Test func aShortPathNeedsOnlyItsOwnWidth() {
        let short = Widths(name: 100, path: 20, pathFloor: 20, gap: 6)
        #expect(GitChangeRowFit(available: 126, widths: short).path == 20)
        #expect(GitChangeRowFit(available: 125, widths: short).path == 0)
    }

    @Test func theTagDropsAfterThePathAndBeforeTheName() {
        // Name 100 + trailing gap 10 + tag 50 = 160.
        #expect(GitChangeRowFit(available: 160, widths: submodule) == GitChangeRowFit(name: 100, path: 0, tag: 50))
        #expect(GitChangeRowFit(available: 159, widths: submodule) == GitChangeRowFit(name: 100, path: 0, tag: 0))
    }

    @Test func theNameTruncatesOnlyWhenNothingElseIsLeft() {
        #expect(GitChangeRowFit(available: 99, widths: submodule) == GitChangeRowFit(name: 99, path: 0, tag: 0))
    }

    @Test func actionsTakeTheirRoomTheSameWay() {
        var hovered = submodule
        hovered.actions = 42
        // Whole: 100 + 6 + 80 + 10 + 50 + 6 + 42 = 294.
        #expect(GitChangeRowFit(available: 294, widths: hovered).path == 80)
        #expect(GitChangeRowFit(available: 264, widths: hovered).path == 50)
        // 100 + 10 + 50 + 6 + 42 = 208: the path has gone, the tag and the name stay.
        #expect(GitChangeRowFit(available: 208, widths: hovered) == GitChangeRowFit(
            name: 100, path: 0, tag: 50, actions: 42
        ))
        #expect(GitChangeRowFit(available: 207, widths: hovered).tag == 0)
        #expect(GitChangeRowFit(available: 152, widths: hovered) == GitChangeRowFit(
            name: 100, path: 0, tag: 0, actions: 42
        ))
        #expect(GitChangeRowFit(available: 151, widths: hovered).name == 99, "the actions keep their room")
    }

    @Test func noRoomAtAllNeverGoesNegative() {
        var hovered = row
        hovered.actions = 42
        #expect(GitChangeRowFit(available: 10, widths: hovered).name == 0)
    }

    @Test func theFloorIsTheMinimumOfThePathWithItsEllipsis() {
        let deep = GitChangeRow(change: GitStatusFactory.change("Packages/GitKit/a.swift"), section: .unstaged)
        #expect(deep.directoryFloor.count == Limits.changeRowPathMinimumCharacters + 1)
        #expect(deep.directoryFloor == "Packag…")
        let short = GitChangeRow(change: GitStatusFactory.change("docs/a.md"), section: .unstaged)
        #expect(short.directoryFloor == "docs")
    }

    @Test func theAccessibilityLabelKeepsWhatTheRowMayDrop() {
        let change = GitStatusFactory.change("vendor/deep/SwiftTerm", worktree: .modified, isSubmodule: true)
        let row = GitChangeRow(change: change, section: .unstaged)
        let english = Locale(identifier: "en")
        let label = row.accessibilityLabel(locale: english)
        #expect(label.hasPrefix("SwiftTerm, vendor/deep, "))
        #expect(label.hasSuffix(row.status.label(locale: english)))
        #expect(label.contains(String(localized: "git.change.submodule", table: "Workspace")))
    }
}

extension GitChangeRowFit {
    /// A fit without actions, for comparing.
    init(name: CGFloat, path: CGFloat, tag: CGFloat) {
        self.init(name: name, path: path, tag: tag, actions: 0)
    }
}
