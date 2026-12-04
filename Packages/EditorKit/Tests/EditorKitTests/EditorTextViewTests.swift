import AppKit
@testable import EditorKit
import Testing

@MainActor
struct EditorTextViewTests {
    @Test func returnKeepsTheLineIndentation() {
        let harness = EditorHarness(text: "func a() {\n    \tlet x = 1\n}")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 25, length: 0))
        harness.textView.insertNewline(nil)
        #expect(harness.buffer.text == "func a() {\n    \tlet x = 1\n    \t\n}")
        #expect(harness.textView.selectedRange() == NSRange(location: 31, length: 0))
    }

    @Test func returnInsideLeadingWhitespaceKeepsOnlyTheWhitespaceBeforeTheCaret() {
        let harness = EditorHarness(text: "    x")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        harness.textView.insertNewline(nil)
        #expect(harness.buffer.text == "  \n    x")
    }

    @Test func tabInsertsSpacesInASpaceIndentedDocument() {
        let harness = EditorHarness(text: "a {\n    b\n}\nxy")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 14, length: 0))
        harness.textView.insertTab(nil)
        #expect(harness.buffer.text == "a {\n    b\n}\nxy  ")
    }

    @Test func tabInsertsATabInATabIndentedDocument() {
        let harness = EditorHarness(text: "a {\n\tb\n}\nxy")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 11, length: 0))
        harness.textView.insertTab(nil)
        #expect(harness.buffer.text == "a {\n\tb\n}\nxy\t")
    }

    @Test func configurationOverridesDetection() {
        let harness = EditorHarness(
            text: "a {\n\tb\n}",
            configuration: TestPalette.configuration(tabWidth: 2, insertsSpacesForTab: true)
        )
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.textView.insertTab(nil)
        #expect(harness.buffer.text == "  a {\n\tb\n}")
    }

    @Test func tabWithMultiLineSelectionIndentsAsOneUndoStep() {
        let original = "one\ntwo\n\nthree\nfour"
        let harness = EditorHarness(text: original)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 5, length: 9))
        harness.textView.insertTab(nil)
        #expect(harness.buffer.text == "one\n    two\n\n    three\nfour")
        #expect(harness.textView.selectedRange() == NSRange(location: 4, length: 18))

        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == original)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func shiftTabOutdentsAsOneUndoStep() {
        let original = "a\n    b\n\tc\n  d"
        let harness = EditorHarness(text: original)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 12))
        harness.textView.insertBacktab(nil)
        #expect(harness.buffer.text == "a\nb\nc\nd")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == original)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func selectionEndingAtLineStartExcludesThatLine() {
        let harness = EditorHarness(text: "a\nb\nc")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 0, length: 4))
        harness.textView.insertTab(nil)
        #expect(harness.buffer.text == "    a\n    b\nc")
    }

    @Test func readOnlyViewRefusesEditsButAllowsSelection() {
        let harness = EditorHarness(
            text: "let x = 1\n    y",
            configuration: TestPalette.configuration(isEditable: false)
        )
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 4, length: 1))
        #expect(harness.textView.selectedRange() == NSRange(location: 4, length: 1))
        #expect(harness.textView.isSelectable)
        harness.type("z")
        harness.textView.insertTab(nil)
        harness.textView.insertNewline(nil)
        harness.textView.insertBacktab(nil)
        #expect(harness.buffer.text == "let x = 1\n    y")
        #expect(!harness.buffer.isDirty)
    }

    /// ADR 2026-12-04-no-writing-tools-in-code: no Writing Tools button over selected code (AUDITFIX).
    @Test func writingToolsAreOff() {
        guard #available(macOS 15.0, *) else {
            return // macOS 14 has no Writing Tools.
        }
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        #expect(harness.textView.writingToolsBehavior == .none)
    }

    @Test func substitutionsAndCheckersAreOffAndFindBarIsOn() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        let view = harness.textView
        #expect(!view.isAutomaticQuoteSubstitutionEnabled)
        #expect(!view.isAutomaticDashSubstitutionEnabled)
        #expect(!view.isAutomaticTextReplacementEnabled)
        #expect(!view.isAutomaticSpellingCorrectionEnabled)
        #expect(!view.isContinuousSpellCheckingEnabled)
        #expect(!view.isGrammarCheckingEnabled)
        #expect(!view.isAutomaticLinkDetectionEnabled)
        #expect(!view.isAutomaticDataDetectionEnabled)
        #expect(!view.isRichText)
        #expect(view.usesFindBar)
        #expect(view.isIncrementalSearchingEnabled)
        #expect(view.allowsUndo)
        #expect(view.textLayoutManager == nil)
        #expect(view.layoutManager?.allowsNonContiguousLayout == true)
    }

    @Test func quotesAreTypedVerbatim() {
        let harness = EditorHarness(text: "")
        defer { harness.close() }
        harness.type("\"a\" -- 'b'")
        #expect(harness.buffer.text == "\"a\" -- 'b'")
    }

    @Test func softWrapIsOffByDefault() throws {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        let container = try #require(harness.textView.textContainer)
        #expect(!container.widthTracksTextView)
        #expect(harness.textView.isHorizontallyResizable)
        var configuration = TestPalette.configuration()
        configuration.wrapsLines = true
        harness.controller.update(buffer: harness.buffer, configuration: configuration)
        #expect(container.widthTracksTextView)
        #expect(!harness.textView.isHorizontallyResizable)
    }

    @Test func undoUsesTheBufferUndoManager() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        #expect(harness.textView.undoManager === harness.buffer.undoManager)
    }

    @Test func currentLineBandSpansTheViewWidthOnlyWithoutSelection() throws {
        let harness = EditorHarness(text: "a\nb\nc")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        let band = try #require(harness.textView.currentLineBand())
        #expect(band.width == harness.textView.bounds.width)
        #expect(band.height > 0)
        harness.textView.setSelectedRange(NSRange(location: 2, length: 1))
        #expect(harness.textView.currentLineBand() == nil)
    }
}
