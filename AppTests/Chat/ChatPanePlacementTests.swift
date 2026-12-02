import CoreGraphics
import Foundation
@testable import Kite
import Testing

/// CHATVIEW P4: which view hosts Chat in each layout, and the terminal's width (it is never resized by maximizing or by
/// A's control; beside the terminal it gets the rest of the area, or keeps it all when there is no room for both).
struct ChatPanePlacementTests {
    private static let minimum: CGFloat = 300

    private func place(
        _ layout: ChatLayout,
        open: Bool = true,
        max: Bool = false,
        width: CGFloat
    ) -> ChatPanePlacement {
        ChatPanePlacement(layout: layout, isOpen: open, isMaximized: max, width: width, minimumWidth: Self.minimum)
    }

    @Test(arguments: ChatLayout.allCases)
    func closedIsTheTerminalAlone(layout: ChatLayout) {
        let closed = place(layout, open: false, max: true, width: 1000)
        #expect(closed.terminalWidth == 1000 && closed.chatWidth == 0 && !closed.coversTerminal)
        #expect(!closed.showsPaneHeader)
    }

    @Test func besideTheTerminalSharesTheArea() {
        let beside = place(.besideTerminal, width: 1000)
        #expect(beside.terminalWidth == 500 && beside.chatWidth == 500)
        #expect(!beside.coversTerminal && beside.showsPaneHeader)
        let wide = place(.besideTerminal, width: 1401)
        #expect(wide.terminalWidth + wide.chatWidth == 1401, "no gap and no overlap")
    }

    @Test func maximizedCoversWithoutResizingTheTerminal() {
        let beside = place(.besideTerminal, width: 1000)
        let maximized = place(.besideTerminal, max: true, width: 1000)
        #expect(maximized.chatWidth == 1000 && maximized.coversTerminal && maximized.showsPaneHeader)
        #expect(maximized.terminalWidth == beside.terminalWidth, "the program is not resized by maximizing")
    }

    @Test func aNarrowAreaGivesThePaneTheWholeWidthOverTheTerminal() {
        let narrow = place(.besideTerminal, width: 599)
        #expect(narrow.chatWidth == 599 && narrow.coversTerminal)
        #expect(narrow.terminalWidth == 599, "the terminal keeps its width under the pane")
        let justEnough = place(.besideTerminal, width: 600)
        #expect(justEnough.chatWidth == 300 && justEnough.terminalWidth == 300 && !justEnough.coversTerminal)
    }

    @Test func inPlaceOfTheTerminalCoversItWithoutAHeader() {
        let inPlace = place(.inPlaceOfTerminal, width: 1000)
        #expect(inPlace.chatWidth == 1000 && inPlace.terminalWidth == 1000 && inPlace.coversTerminal)
        #expect(!inPlace.showsPaneHeader, "A's control is on the tab bar")
    }

    @Test func toggleAvailability() {
        #expect(ChatToggleAvailability(hasTab: false, isClaudeTab: true, isOpen: true) == .noTab)
        #expect(ChatToggleAvailability(hasTab: true, isClaudeTab: true, isOpen: false) == .available)
        #expect(ChatToggleAvailability(hasTab: true, isClaudeTab: false, isOpen: true) == .available)
        #expect(ChatToggleAvailability(hasTab: true, isClaudeTab: false, isOpen: false) == .notClaudeTab)
    }

    @Test func homePathsAreAbbreviatedWithTheGivenHome() {
        let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)
        #expect(ChatHomePath.abbreviate("/Users/sample", home: home) == "~")
        #expect(ChatHomePath.abbreviate("/Users/sample/.claude/", home: home) == "~/.claude")
        #expect(ChatHomePath.abbreviate("/Users/sampler/.claude", home: home) == "/Users/sampler/.claude")
        #expect(ChatHomePath.abbreviate("/x", home: URL(filePath: "/")) == "/x")
    }
}
