@testable import TerminalCore
import Testing

/// Step 50 A11, FR-TERM-70: Copy Clean on text as the engines copy it from an agent's screen (invented content).
struct TerminalCleanCopyTests {
    /// Trailing blanks as a selection copies them (written out so no editor trims them).
    static let pad = "   "

    /// A Claude Code style answer: `⏺` paragraphs with a 2-space hanging indent, a tool call with its `⎿` result, a
    /// `●` list item, trailing spaces from the selection.
    @Test func claudeStyleAnswerLosesMarkersIndentAndTrailingSpaces() {
        let copied = """
        ⏺ The parser splits the input at each comma\(Self.pad)
          and keeps quoted fields whole.

          A second paragraph of the same answer.
        ⏺ Update(Sources/Meadow/Parser.swift)
          ⎿  Updated Sources/Meadow/Parser.swift with 2 additions
             and 1 removal
        ● Run the tests again\(Self.pad)
        """
        #expect(TerminalCleanCopy.clean(copied) == """
        The parser splits the input at each comma
        and keeps quoted fields whole.

        A second paragraph of the same answer.
        Update(Sources/Meadow/Parser.swift)
        Updated Sources/Meadow/Parser.swift with 2 additions
        and 1 removal
        Run the tests again
        """)
    }

    /// Claude Code's rounded input box: the borders go, the rows lose their edges and padding, inner text stays.
    @Test func boxedInputLosesItsFrame() {
        let copied = """
        ╭──────────────────────────────╮
        │ > rename the helper to load  │
        │   and update its callers     │
        │                              │
        ╰──────────────────────────────╯
        """
        #expect(TerminalCleanCopy.clean(copied) == """
        > rename the helper to load
          and update its callers

        """)
    }

    /// The welcome box with an indent before its frame, and a bare rule above a prompt.
    @Test func indentedBoxAndBareRuleGo() {
        let copied = "  ╭────╮\n  │ ✻ Welcome │\n  ╰────╯\n────────\n> next"
        #expect(TerminalCleanCopy.clean(copied) == "✻ Welcome\n> next")
    }

    /// A table keeps its inner `│` (and, as drawn, its grid); only trailing spaces go.
    @Test func tableKeepsItsColumns() {
        let copied = """
        ┌───────┬───────┐\(Self.pad)
        │ Name  │ Value │\(Self.pad)
        ├───────┼───────┤
        │ alpha │ 1     │
        └───────┴───────┘
        """
        let cleaned = TerminalCleanCopy.clean(copied)
        #expect(cleaned == """
        ┌───────┬───────┐
        │ Name  │ Value │
        ├───────┼───────┤
        │ alpha │ 1     │
        └───────┴───────┘
        """)
        #expect(cleaned.split(separator: "\n")[3].filter { $0 == "│" }.count == 3)
    }

    /// A frame row with an inner `│` keeps it: only the edges go.
    @Test func innerBarOfAFrameRowStays() {
        #expect(TerminalCleanCopy.clean("│ left │ right │") == "left │ right")
    }

    /// Text with no drawing is unchanged apart from trailing spaces; a `│` or marker inside a line stays.
    @Test func plainTextIsUnchanged() {
        let copied = "let a = b | c   \n    indented code\nsee ⏺ here and a │ there\n"
        #expect(TerminalCleanCopy.clean(copied) == "let a = b | c\n    indented code\nsee ⏺ here and a │ there\n")
    }

    /// The hanging indent ends at a line indented less than the marker's text, and deeper indents keep the rest.
    @Test func hangingIndentEndsAtALesserIndent() {
        let copied = "⏺ Steps:\n    1. first\n  2. second\nnot part of it\n  indented on its own"
        let expected = "Steps:\n  1. first\n2. second\nnot part of it\n  indented on its own"
        #expect(TerminalCleanCopy.clean(copied) == expected)
    }

    @Test func emptyTextStaysEmpty() {
        #expect(TerminalCleanCopy.clean("") == "")
        #expect(TerminalCleanCopy.clean("   ") == "")
    }
}
