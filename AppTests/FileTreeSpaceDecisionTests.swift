import Foundation
@testable import Kite
import SwiftUI
import Testing

/// TREEQL: what Space does in the focused Files tree, and which presses start a type-select. Pure.
struct FileTreeSpaceDecisionTests {
    private let file = URL(filePath: "/project/a.txt", directoryHint: .notDirectory)
    private let folder = URL(filePath: "/project/src", directoryHint: .isDirectory)

    private func decide(
        _ selection: URL?, showing: Bool = false, renaming: Bool = false, typeSelecting: Bool = false
    ) -> FileTreeSpaceDecision {
        FileTreeSpaceDecision.decide(
            selection: selection, isShowing: showing, isRenaming: renaming, isTypeSelecting: typeSelecting
        )
    }

    @Test func spaceOpensTheSelectedFileOrFolder() {
        #expect(decide(file) == .open(file))
        #expect(decide(folder) == .open(folder), "a folder shows in Quick Look, as in Finder")
    }

    @Test func spaceClosesAnOpenPanel() {
        #expect(decide(file, showing: true) == .close)
    }

    @Test func nothingSelectedLeavesTheKeyAlone() {
        #expect(decide(nil) == .passThrough)
    }

    @Test func theNameSheetAndATypeSelectKeepTheSpace() {
        #expect(decide(file, renaming: true) == .passThrough)
        #expect(decide(file, showing: true, renaming: true) == .passThrough)
        #expect(decide(file, typeSelecting: true) == .passThrough)
    }

    @Test func lettersStartATypeSelectButSpaceArrowsAndCommandsDoNot() {
        #expect(FileTreeSpaceDecision.isTypeSelectKey("a", modifiers: []))
        #expect(FileTreeSpaceDecision.isTypeSelectKey("Ä", modifiers: [.shift]))
        #expect(FileTreeSpaceDecision.isTypeSelectKey("7", modifiers: []))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey(" ", modifiers: []))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey("c", modifiers: [.command]))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey("a", modifiers: [.control]))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey(String(KeyEquivalent.downArrow.character), modifiers: []))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey("\r", modifiers: []))
        #expect(!FileTreeSpaceDecision.isTypeSelectKey("", modifiers: []))
    }
}
