@testable import CoreKit
import Foundation
import Testing

struct ClaudeSessionNameTests {
    @Test func aPlainFolderNameIsTheName() {
        #expect(ClaudeSessionName.base(folderName: "Kite") == "Kite")
    }

    @Test func spacesInsideAreKeptAndAroundAreTrimmed() {
        #expect(ClaudeSessionName.base(folderName: "  My Project ") == "My Project")
    }

    @Test func vietnameseIsKept() {
        #expect(ClaudeSessionName.base(folderName: "Dự án mới") == "Dự án mới")
    }

    @Test func leadingDashesAreDropped() {
        #expect(ClaudeSessionName.base(folderName: "--rm -rf") == "rm -rf")
        #expect(ClaudeSessionName.base(folderName: "- x") == "x")
    }

    @Test func controlCharactersAreDropped() {
        #expect(ClaudeSessionName.base(folderName: "Ki\nte\u{1B}") == "Kite")
    }

    @Test(arguments: ["", "   ", "---", "\n", "- -"])
    func nothingLeftMeansNoName(folderName: String) {
        #expect(ClaudeSessionName.base(folderName: folderName) == nil)
    }

    @Test func theFirstSessionGetsTheBaseName() {
        #expect(ClaudeSessionName.distinct("Kite", taken: []) == "Kite")
        #expect(ClaudeSessionName.distinct("Kite", taken: ["Other"]) == "Kite")
    }

    @Test func theSecondAndThirdGetNumbers() {
        #expect(ClaudeSessionName.distinct("Kite", taken: ["Kite"]) == "Kite-2")
        #expect(ClaudeSessionName.distinct("Kite", taken: ["Kite", "Kite-2"]) == "Kite-3")
    }

    @Test func aFreedNumberIsReused() {
        #expect(ClaudeSessionName.distinct("Kite", taken: ["Kite", "Kite-3"]) == "Kite-2")
        #expect(ClaudeSessionName.distinct("Kite", taken: ["Kite-2"]) == "Kite")
    }

    // MARK: Two open projects with the same folder name (HUB-C)

    private static func folder(_ path: String) -> URL {
        URL(filePath: path, directoryHint: .isDirectory)
    }

    @Test func aProjectAloneOrWithOtherNamesKeepsItsFolderName() {
        let kite = Self.folder("/work/Kite")
        #expect(ClaudeSessionName.base(project: kite, among: []) == "Kite")
        #expect(ClaudeSessionName.base(project: kite, among: [kite, Self.folder("/work/Other")]) == "Kite")
    }

    @Test func theSameProjectTwiceIsNoClash() {
        let open = [Self.folder("/work/Kite/")]
        #expect(ClaudeSessionName.base(project: Self.folder("/work/Kite"), among: open) == "Kite")
    }

    @Test func twoFoldersWithOneNameGetTheirParentsBoth() {
        let work = Self.folder("/work/Kite")
        let home = Self.folder("/home/me/Kite")
        let open = [work, home]
        #expect(ClaudeSessionName.base(project: work, among: open) == "Kite@work")
        #expect(ClaudeSessionName.base(project: home, among: open) == "Kite@me")
    }

    @Test func sameParentsGoUpUntilTheyDiffer() {
        let first = Self.folder("/a/src/Kite")
        let second = Self.folder("/b/src/Kite")
        let open = [first, second]
        #expect(ClaudeSessionName.base(project: first, among: open) == "Kite@src@a")
        #expect(ClaudeSessionName.base(project: second, among: open) == "Kite@src@b")
    }

    @Test func aNestedCopyStillGetsADistinctName() {
        let outer = Self.folder("/a/Kite")
        let inner = Self.folder("/x/a/Kite")
        let open = [outer, inner]
        let names = [outer, inner].compactMap { ClaudeSessionName.base(project: $0, among: open) }
        #expect(names == ["Kite@a", "Kite@a@x"])
    }

    @Test func aParentNameIsCleanedLikeTheFolderName() {
        let open = [Self.folder("/work/--tmp/Kite"), Self.folder("/work/Kite")]
        #expect(ClaudeSessionName.base(project: open[0], among: open) == "Kite@tmp")
    }

    @Test func aFolderAtTheRootClashesWithoutAParentToAdd() {
        let open = [Self.folder("/Kite"), Self.folder("/work/Kite")]
        #expect(ClaudeSessionName.base(project: open[0], among: open) == "Kite")
        #expect(ClaudeSessionName.base(project: open[1], among: open) == "Kite@work")
    }

    @Test func aFolderNameThatLeavesNothingHasNoName() {
        #expect(ClaudeSessionName.base(project: Self.folder("/work/---"), among: [Self.folder("/b/---")]) == nil)
    }
}
