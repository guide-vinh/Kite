import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

/// Brief LC1-p7: the pure decisions of the step 43 checks (43.1–43.9).
struct T43Tests {
    @Test func displayTitleDropsOnlyTheOwnShellPrefix() {
        #expect(T43TitleRule.shellTitle(shell: "zsh", folder: "Packages") == "zsh — Packages")
        #expect(T43TitleRule.expectedDisplay(sessionTitle: "zsh — Packages", shell: "zsh") == "Packages")
        #expect(T43TitleRule.expectedDisplay(sessionTitle: "claude — Kite", shell: "zsh") == "claude — Kite")
        #expect(T43TitleRule.expectedDisplay(sessionTitle: "zshrc", shell: "zsh") == "zshrc")
        #expect(T43TitleRule.expectedDisplay(sessionTitle: "zsh — ", shell: "zsh") == "zsh")
        #expect(T43TitleRule.expectedDisplay(sessionTitle: "other", shell: "") == "other")
        #expect(T43TitleRule.shellName(path: "/bin/zsh") == "zsh")
    }

    @Test func oscCommandTypesOnlyASCII() {
        let command = T43TitleRule.oscCommand(title: "zsh — Packages")
        #expect(command == "printf '\\033]2;zsh \\342\\200\\224 Packages\\007'")
        let ascii = command.unicodeScalars.allSatisfy(\.isASCII)
        #expect(ascii)
        #expect(T43TitleRule.oscCommand(title: "other") == "printf '\\033]2;other\\007'")
        #expect(T43TitleRule.printfEscaped("a'b%") == "a\\047b\\045")
    }

    @Test func overflowLabelsGiveTheirSides() throws {
        let right = try #require(T43Overflow.counts(label: "3 more tabs"))
        #expect(right.leading == 0 && right.trailing == 3)
        let left = try #require(T43Overflow.counts(label: "1 more tab on the left"))
        #expect(left.leading == 1 && left.trailing == 0)
        let both = try #require(T43Overflow.counts(label: T43Labels.overflowBoth(leading: 2, trailing: 1)))
        #expect(both.leading == 2 && both.trailing == 1)
        #expect(T43Labels
            .overflowBoth(leading: 2, trailing: 1) == "2 more tabs on the left and 1 more tab on the right")
        #expect(T43Overflow.counts(label: "Running, zsh — in-sync") == nil)
        #expect(T43Overflow.counts(label: "New Tab") == nil)
        #expect(T43Overflow.counts(label: "0 more tabs") == nil)
    }

    @Test func hiddenPillsAndTheirMenu() {
        let pills = (0 ..< 5).map { CGRect(x: CGFloat($0) * 100, y: 0, width: 90, height: 24) }
        let viewport = CGRect(x: 200, y: 0, width: 190, height: 24)
        let hidden = T43Overflow.hidden(pills, viewport: viewport, tolerance: 1.5)
        #expect(hidden.left == [0, 1] && hidden.right == [4])
        #expect(T43Overflow.expectedMenu(left: ["t1", "t2"], right: ["t5"]) == ["t1", "t2", "", "t5"])
        #expect(T43Overflow.expectedMenu(left: ["t1"], right: []) == ["t1"])
    }

    @Test func bannerPathRules() {
        let home = URL(fileURLWithPath: "/home/sample")
        let folder = URL(fileURLWithPath: "/home/sample/fixtures/t43-watch/Kite/")
        let path = T43Banner.displayPath(folder, home: home)
        #expect(path == "~/fixtures/t43-watch/Kite")
        let message = T43Labels.watchFailed(path: path)
        #expect(T43Banner.issues(message, expectedPath: path).isEmpty)
        let glued = "Changes in “\(T43Banner.glued(path))” can’t be watched."
        #expect(T43Banner.issues(glued, expectedPath: path).isEmpty && T43Banner.isGlued(glued, path: path))
        #expect(!T43Banner.isGlued(message, path: path))
        #expect(!T43Banner.issues(T43Labels.watchFailed(path: path + "/"), expectedPath: path).isEmpty)
        let outside = T43Banner.displayPath(URL(fileURLWithPath: "/tmp/Kite"), home: home)
        #expect(!T43Banner.issues(T43Labels.watchFailed(path: outside), expectedPath: outside).isEmpty)
    }

    @Test func zoomGap() {
        let zoom = CGRect(x: 58, y: 13, width: 14, height: 14)
        #expect(T43Gap.gap(zoomButton: zoom, panelLeadingEdge: 84) == 12)
        #expect(T43Gap.keeps(11, minimum: 12, tolerance: 1.5))
        #expect(!T43Gap.keeps(4, minimum: 12, tolerance: 1.5))
    }

    @Test func tooltipLinesInBothLanguages() {
        let english = T43RailTexts(.english)
        #expect(english.expectedHelpLines(changes: 1) == ["1 uncommitted change", "Terminal bell rang"])
        #expect(english.changesHelp(12) == "12 uncommitted changes")
        let vietnamese = T43RailTexts(.vietnamese)
        #expect(vietnamese.expectedHelpLines(changes: 1) == ["1 thay đổi chưa commit", "Chuông terminal đã reo"])
        #expect(vietnamese.rail == "Dự án" && vietnamese.terminate == "Kết thúc")
        let help = "1 uncommitted change\nTerminal running\nTerminal bell rang"
        #expect(T43RailTexts.helpHasLines(help, english.expectedHelpLines(changes: 1)))
        #expect(!T43RailTexts.helpHasLines(
            "Terminal bell rang\n1 uncommitted change",
            english
                .expectedHelpLines(changes: 1)
        ))
        #expect(!T43RailTexts.helpHasLines(nil, ["Terminal bell rang"]))
    }
}
