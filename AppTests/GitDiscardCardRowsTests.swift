import CoreKit
@testable import Kite
import Testing

/// The discard card's file rows read as the panel's rows do (GITPOLISH): a rename "Old.swift → Renamed.swift" with its
/// folder, a move with both paths and no folder, a plain file as its name and folder; the glyph follows the new name.
struct GitDiscardCardRowsTests {
    private typealias Factory = GitStatusFactory

    private func renamed(_ path: String, from original: String) -> GitChangeRow {
        let change = Factory.change(
            path, index: .renamed, worktree: .modified, kind: .renamedOrCopied, originalPath: original
        )
        return GitChangeRow(change: change, section: .unstaged)
    }

    @Test func aRenameReadsAsThePanelRow() throws {
        let change = renamed("Packages/Renamed.swift", from: "Packages/Old.swift")
        let row = try #require(BranchConflictRow.rows(discarding: [change]).first)
        #expect(row.fileName == change.fileName)
        #expect(row.fileName.contains("Old.swift"))
        #expect(row.fileName.contains("Renamed.swift"))
        #expect(row.directory == "Packages")
        #expect(row.symbolName == "Renamed.swift")
        #expect(row.status == change.status)
    }

    @Test func aMoveShowsBothPathsAndNoFolder() throws {
        let change = renamed("App/Renamed.swift", from: "Packages/Old.swift")
        let row = try #require(BranchConflictRow.rows(discarding: [change]).first)
        #expect(row.fileName == change.displayPath)
        #expect(row.directory.isEmpty)
        #expect(row.symbolName == "Renamed.swift")
    }

    @Test func aPlainFileKeepsItsNameAndFolder() throws {
        let change = GitChangeRow(change: Factory.change("docs/Old.md", worktree: .deleted), section: .unstaged)
        let row = try #require(BranchConflictRow.rows(discarding: [change]).first)
        #expect(row.fileName == "Old.md")
        #expect(row.directory == "docs")
        #expect(row.symbolName == "Old.md")
    }
}
