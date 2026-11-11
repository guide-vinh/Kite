import CoreKit
@testable import EditorKit
import Foundation
import Testing

struct SaveCleanupTests {
    private let both = SaveCleanupOptions(trimsTrailingWhitespace: true, ensuresFinalNewline: true)
    private let trim = SaveCleanupOptions(trimsTrailingWhitespace: true, ensuresFinalNewline: false)
    private let newline = SaveCleanupOptions(trimsTrailingWhitespace: false, ensuresFinalNewline: true)

    private func units(_ text: String) -> [UInt16] {
        Array(text.utf16)
    }

    @Test func trimRemovesSpacesAndTabsAtEveryLineEnd() {
        let result = SaveCleanup.apply(to: "a  \n\tb\t \n  \nc ", options: trim, lineEnding: .lf)
        #expect(result == "a\n\tb\n\nc")
    }

    @Test func trimKeepsOtherWhitespaceAndUnicode() {
        let text = "é🪁 \u{00A0}\nx\u{3000} \n"
        #expect(units(SaveCleanup.apply(to: text, options: trim, lineEnding: .lf)) == units("é🪁 \u{00A0}\nx\u{3000}\n"))
    }

    @Test func finalNewlineIsAddedOnlyWhenMissing() {
        #expect(SaveCleanup.apply(to: "a\nb", options: newline, lineEnding: .lf) == "a\nb\n")
        #expect(SaveCleanup.apply(to: "a\nb\n", options: newline, lineEnding: .lf) == "a\nb\n")
        #expect(SaveCleanup.apply(to: "a\n\n", options: newline, lineEnding: .lf) == "a\n\n")
    }

    @Test func singleEndingFilesGetALineFeedInTheBuffer() {
        // CRLF and CR files hold `\n` breaks in the buffer; the file service writes the file's own breaks.
        for ending in [LineEnding.lf, .crlf, .cr] {
            #expect(SaveCleanup.apply(to: "a ", options: both, lineEnding: ending) == "a\n")
        }
    }

    @Test func mixedFilesGetTheirFirstLineEnding() {
        #expect(units(SaveCleanup.apply(to: "a\r\nb\nc", options: newline, lineEnding: .mixed)) ==
            units("a\r\nb\nc\r\n"))
        #expect(units(SaveCleanup.apply(to: "a\rb\r\nc", options: newline, lineEnding: .mixed)) == units("a\rb\r\nc\r"))
        #expect(units(SaveCleanup.apply(to: "a\nb\r\nc", options: newline, lineEnding: .mixed)) == units("a\nb\r\nc\n"))
    }

    @Test func mixedFilesAreTrimmedBeforeEveryKindOfBreak() {
        let text = "a \r\nb\t\rc  \nd "
        #expect(units(SaveCleanup.apply(to: text, options: trim, lineEnding: .mixed)) == units("a\r\nb\rc\nd"))
    }

    @Test func emptyAndWhitespaceOnlyTextStaysWithoutABreak() {
        #expect(SaveCleanup.apply(to: "", options: both, lineEnding: .lf) == "")
        #expect(SaveCleanup.apply(to: " \t ", options: both, lineEnding: .lf) == "")
        #expect(SaveCleanup.apply(to: "  \n \t", options: both, lineEnding: .lf) == "\n")
    }

    @Test func noOptionsChangeNothing() {
        let off = SaveCleanupOptions(trimsTrailingWhitespace: false, ensuresFinalNewline: false)
        #expect(off.isEmpty)
        #expect(SaveCleanup.apply(to: "a  \nb", options: off, lineEnding: .lf) == "a  \nb")
    }

    @Test func changedRangeKeepsTheCommonPrefixAndSuffix() {
        let edit = EditorBuffer.changedRange(from: units("ab  \ncd  \nef"), to: units("ab\ncd\nef"))
        #expect(edit.range == NSRange(location: 2, length: 7))
        #expect(edit.replacement == "\ncd")
        let append = EditorBuffer.changedRange(from: units("x"), to: units("x\n"))
        #expect(append.range == NSRange(location: 1, length: 0))
        #expect(append.replacement == "\n")
    }
}
