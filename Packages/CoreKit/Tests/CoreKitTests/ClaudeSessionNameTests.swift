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
}
