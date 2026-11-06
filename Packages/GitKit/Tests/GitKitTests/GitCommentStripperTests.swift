import Foundation
@testable import GitKit
import Testing

/// The prepared-message cleaner, on fixture text.
struct GitCommentStripperTests {
    private static let conflicted = """
    Merge branch 'other'

    # Conflicts:
    #\tc.txt
    #\tname with spaces.txt
    #
    # It looks like you may be committing a merge.

    """

    @Test func dropsTheConflictsBlockAndTrailingBlankLines() {
        #expect(GitCommentStripper(commentPrefix: "#").strip(Self.conflicted) == "Merge branch 'other'")
    }

    @Test func aCustomPrefixLeavesHashLinesAlone() {
        let text = "Merge branch 'other'\n\n# issue 12 stays\n; Conflicts:\n;\tc.txt\n"
        #expect(GitCommentStripper(commentPrefix: ";").strip(text) == "Merge branch 'other'\n\n# issue 12 stays")
    }

    @Test func onlyTheLineStartCounts() {
        let text = "Subject\n\n  # indented is text\nC# is text\n"
        #expect(GitCommentStripper(commentPrefix: "#").strip(text) == "Subject\n\n  # indented is text\nC# is text")
    }

    @Test func aMultiCharacterPrefix() {
        #expect(GitCommentStripper(commentPrefix: "//").strip("a\n// b\n/ c\n") == "a\n/ c")
    }

    @Test func blankLinesInsideTheMessageStay() {
        #expect(GitCommentStripper(commentPrefix: "#").strip("a\n\n\nb\n \n\t\n\n") == "a\n\n\nb")
    }

    @Test func onlyCommentsLeaveNothing() {
        #expect(GitCommentStripper(commentPrefix: "#").strip("# a\n#\n\n").isEmpty)
    }

    @Test(arguments: [
        ("core.commentchar\n;\0", ";"),
        ("core.commentchar\nauto\0", "#"),
        ("core.commentchar\n\0", "#"),
        ("core.commentchar\n;\0core.commentstring\n//\0", "//"),
        ("core.commentchar\0", "#"),
        ("", "#"),
    ])
    func theConfiguredPrefix(output: String, prefix: String) {
        #expect(GitCommentStripper.commentPrefix(configOutput: Data(output.utf8)) == prefix)
    }
}
