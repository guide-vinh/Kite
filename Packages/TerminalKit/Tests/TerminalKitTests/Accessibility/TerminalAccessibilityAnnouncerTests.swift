@testable import TerminalKit
import Testing

/// Which output the announcer collects (brief T15 Scope 3), without a view: absolute line numbers and a line table.
struct TerminalAccessibilityAnnouncerTests {
    private static let start = ContinuousClock.now

    /// One frame with the cursor on `line`; `lines` gives every line's text (all on screen from line 0).
    private static func take(
        _ announcer: inout TerminalAccessibilityAnnouncer, line: Int, changed: Bool = true,
        alternate: Bool = false, at offset: Duration = .seconds(10), lines: [String]
    ) {
        announcer.take(
            cursorLine: line, screenFirstLine: 0, isAlternateScreen: alternate, cursorLineChanged: changed,
            now: start + offset
        ) { lines.indices.contains($0) ? lines[$0] : nil }
    }

    @Test func theFirstFrameOnlyStartsTracking() {
        var announcer = TerminalAccessibilityAnnouncer()
        Self.take(&announcer, line: 3, lines: ["a", "b", "c", "d"])
        #expect(announcer.cursorLine == 3)
        #expect(!announcer.hasPending)
        #expect(announcer.takeAnnouncement(cursorLineText: "d") == nil)
    }

    @Test func passedLinesAndTheChangedCursorLineAreAnnounced() {
        var announcer = TerminalAccessibilityAnnouncer()
        Self.take(&announcer, line: 0, lines: [""])
        let lines = ["one", "", "two", "$ "]
        Self.take(&announcer, line: 3, lines: lines)
        #expect(announcer.pendingLines == ["one", "two"], "blank lines are not announced")
        #expect(announcer.takeAnnouncement(cursorLineText: "$ ") == "one\ntwo\n$ ")
        #expect(!announcer.hasPending)
    }

    @Test func aLineAnnouncedWhileWrittenIsLaterAnnouncedOnlyWithWhatWasAdded() {
        var announcer = TerminalAccessibilityAnnouncer()
        Self.take(&announcer, line: 0, lines: [""])
        Self.take(&announcer, line: 0, lines: ["Compiling"])
        #expect(announcer.takeAnnouncement(cursorLineText: "Compiling") == "Compiling")
        Self.take(&announcer, line: 0, lines: ["Compiling... done"])
        #expect(announcer.takeAnnouncement(cursorLineText: "Compiling... done") == "... done")
        Self.take(&announcer, line: 1, changed: false, lines: ["Compiling... done!", ""])
        #expect(announcer.takeAnnouncement(cursorLineText: "") == "!")
    }

    @Test func theEchoOfTypingIsNotAnnounced() {
        var announcer = TerminalAccessibilityAnnouncer()
        Self.take(&announcer, line: 0, at: .zero, lines: ["$ "])
        announcer.noteTypedInput(at: Self.start + .seconds(1))
        Self.take(&announcer, line: 0, at: .seconds(1) + .milliseconds(20), lines: ["$ ls"])
        #expect(!announcer.hasPending, "the cursor line changed right after typing")
        #expect(announcer.echoLine == 0)
        Self.take(&announcer, line: 2, changed: false, at: .seconds(3), lines: ["$ ls", "file.txt", "$ "])
        #expect(announcer.pendingLines == ["file.txt"], "the echoed line is skipped when the cursor leaves it")
        #expect(announcer.echoLine == nil)
    }

    @Test func aScreenSwitchStartsAgain() {
        var announcer = TerminalAccessibilityAnnouncer()
        Self.take(&announcer, line: 0, lines: [""])
        Self.take(&announcer, line: 2, lines: ["x", "y", ""])
        #expect(announcer.hasPending)
        Self.take(&announcer, line: 5, alternate: true, lines: ["x", "y", "z", "w", "v", "u"])
        #expect(!announcer.hasPending)
        #expect(announcer.isAlternateScreen)
    }

    @Test func theAnnouncementIsCappedAtAClusterBoundary() throws {
        var announcer = TerminalAccessibilityAnnouncer(maxLength: 10)
        Self.take(&announcer, line: 0, lines: [""])
        let nfd = "e\u{0302}\u{0301}"
        let long = String(repeating: nfd, count: 30)
        Self.take(&announcer, line: 3, changed: false, lines: [long, long, long, ""])
        #expect(announcer.pendingLines.count == 1, "collecting stops at the cap")
        let announcement = announcer.takeAnnouncement(cursorLineText: "")
        let text = try #require(announcement)
        #expect(text.count == 10)
        #expect(text.unicodeScalars.count == 30)
        #expect(text.allSatisfy { $0 == Character(nfd) })
    }
}
