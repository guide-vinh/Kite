import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX1-15 for the tree, Quick Open, branch popup and Command History rows: no tooltip that only repeats the row.
struct ListRowTooltipTests {
    private static let root = URL(filePath: "/projects/harbor", directoryHint: .isDirectory)

    private func quickOpenRow(_ path: String) -> QuickOpenRow {
        let match = FuzzyMatch(
            entry: IndexedEntry(relativePath: path, isDirectory: false),
            score: 1,
            matchedOffsets: []
        )
        return QuickOpenRow(match: match, root: Self.root)
    }

    @Test func aTreeRowShowsItsNameOnlyWhileTruncated() {
        #expect(ListRowTooltip.treeRow(name: "Package.swift", isNameTruncated: false) == nil)
        #expect(ListRowTooltip.treeRow(name: "Package.swift", isNameTruncated: true) == "Package.swift")
    }

    @Test(arguments: [
        (false, false, nil),
        (true, false, "Sources/App/main.swift"),
        (false, true, "Sources/App/main.swift")
    ])
    func aQuickOpenRowShowsThePathOnlyWhileANameOrFolderIsCut(name: Bool, folder: Bool, expected: String?) {
        let row = quickOpenRow("Sources/App/main.swift")
        #expect(ListRowTooltip.quickOpenRow(row, isNameTruncated: name, isFolderTruncated: folder) == expected)
    }

    @Test func aRootLevelQuickOpenRowShowsNothingWhenWhole() {
        #expect(ListRowTooltip.quickOpenRow(
            quickOpenRow("README.md"),
            isNameTruncated: false,
            isFolderTruncated: false
        ) == nil)
    }

    @Test func aBranchRowShowsItsNameOnlyWhileTruncated() {
        #expect(ListRowTooltip.branchRow(name: "feature/rail", isNameTruncated: false) == nil)
        #expect(ListRowTooltip.branchRow(name: "feature/rail", isNameTruncated: true) == "feature/rail")
    }

    @Test func aCommandHistoryRowShowsTheCommandWhenCutOrOnSeveralLines() {
        #expect(ListRowTooltip.commandHistoryRow(command: "make test", shown: "make test", isTruncated: false) == nil)
        #expect(ListRowTooltip
            .commandHistoryRow(command: "make test", shown: "make test", isTruncated: true) == "make test")
        let twoLines = "cd build\nmake test"
        #expect(ListRowTooltip
            .commandHistoryRow(command: twoLines, shown: "cd build make test", isTruncated: false) == twoLines)
    }
}
