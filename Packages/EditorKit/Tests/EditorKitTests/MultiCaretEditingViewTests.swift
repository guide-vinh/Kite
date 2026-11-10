import AppKit
@testable import EditorKit
import Testing

/// Editing with several carets in a hosted editor: each key is ONE undo step with the right text and carets.
@MainActor
struct MultiCaretEditingViewTests {
    static let text = "alpha\n  beta\ngamma\n"

    private func harness(
        _ text: String = text,
        carets offsets: [Int],
        configuration: EditorConfiguration = TestPalette.configuration()
    ) -> EditorHarness {
        let harness = EditorHarness(text: text, configuration: configuration)
        harness.textView.setCarets(CaretSet(offsets.map(Caret.init(at:))))
        return harness
    }

    /// Runs `edit`, then checks the text and carets, that ONE undo restores the text and one redo repeats it.
    private func expect(
        _ edit: (EditorTextView) -> Void,
        on text: String = text,
        carets offsets: [Int],
        gives expected: String,
        carets after: [Int],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let harness = harness(text, carets: offsets)
        defer { harness.close() }
        edit(harness.textView)
        harness.finishEvent()
        #expect(harness.buffer.text == expected, sourceLocation: sourceLocation)
        #expect(harness.textView.caretSet.carets.map(\.head) == after, sourceLocation: sourceLocation)
        #expect(harness.buffer.isDirty, sourceLocation: sourceLocation)
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == text, "one undo step", sourceLocation: sourceLocation)
        #expect(!harness.buffer.isDirty, sourceLocation: sourceLocation)
        harness.buffer.undoManager.redo()
        #expect(harness.buffer.text == expected, sourceLocation: sourceLocation)
    }

    @Test func typingActsOnEveryCaret() {
        expect(
            { $0.insertText("x", replacementRange: $0.selectedRange()) },
            carets: [0, 8, 13],
            gives: "xalpha\n  xbeta\nxgamma\n",
            carets: [1, 10, 16]
        )
    }

    @Test func deleteAndForwardDeleteActOnEveryCaret() {
        expect(
            { $0.doCommand(by: #selector(NSResponder.deleteBackward(_:))) },
            carets: [1, 9, 14],
            gives: "lpha\n  eta\namma\n",
            carets: [0, 7, 11]
        )
        expect(
            { $0.doCommand(by: #selector(NSResponder.deleteForward(_:))) },
            carets: [0, 8, 13],
            gives: "lpha\n  eta\namma\n",
            carets: [0, 7, 11]
        )
    }

    @Test func returnKeepsEachLinesIndentation() {
        expect(
            { $0.doCommand(by: #selector(NSResponder.insertNewline(_:))) },
            carets: [5, 12],
            gives: "alpha\n\n  beta\n  \ngamma\n",
            carets: [6, 16]
        )
    }

    @Test func tabAndShiftTabActOnEveryCaret() {
        expect(
            { $0.doCommand(by: #selector(NSResponder.insertTab(_:))) },
            carets: [0, 13],
            gives: "    alpha\n  beta\n    gamma\n",
            carets: [4, 21]
        )
        expect(
            { $0.doCommand(by: #selector(NSResponder.insertBacktab(_:))) },
            carets: [3, 10],
            gives: "alpha\nbeta\ngamma\n",
            carets: [3, 8]
        )
    }

    @Test func pasteGivesOneLinePerCaretOrTheWholeTextEach() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite-test-carets-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("1\n2\n3", forType: .string)
        expect(
            { $0.caretPasteboard = pasteboard; $0.paste(nil) },
            carets: [0, 6, 13],
            gives: "1alpha\n2  beta\n3gamma\n",
            carets: [1, 8, 16]
        )
        pasteboard.clearContents()
        pasteboard.setString("<>", forType: .string)
        expect(
            { $0.caretPasteboard = pasteboard; $0.paste(nil) },
            carets: [0, 13],
            gives: "<>alpha\n  beta\n<>gamma\n",
            carets: [2, 17]
        )
    }

    @Test func copyJoinsTheSelectionsAndCutDeletesThemAsOneStep() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite-test-carets-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.caretPasteboard = pasteboard
        let selections = [NSRange(location: 0, length: 2), NSRange(location: 8, length: 4)]
        harness.textView.setCarets(CaretSet(ranges: selections))
        harness.textView.copy(nil)
        #expect(pasteboard.string(forType: .string) == "al\nbeta")
        #expect(harness.buffer.text == Self.text)
        harness.textView.cut(nil)
        harness.finishEvent()
        #expect(harness.buffer.text == "pha\n  \ngamma\n")
        #expect(harness.textView.caretSet.carets.map(\.head) == [0, 6])
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == Self.text)
    }

    @Test func autoCloseIsSkippedWithSeveralCarets() {
        var configuration = TestPalette.configuration()
        configuration.autoClosesBrackets = true
        let harness = harness(carets: [0, 13], configuration: configuration)
        defer { harness.close() }
        harness.type("(")
        #expect(harness.buffer.text == "(alpha\n  beta\n(gamma\n")
        #expect(harness.textView.autoClosedOffsets.isEmpty)
    }

    @Test func aReadOnlyEditorKeepsItsCaretsButRefusesEdits() {
        let configuration = TestPalette.configuration(isEditable: false)
        let harness = harness(carets: [0, 13], configuration: configuration)
        defer { harness.close() }
        #expect(harness.textView.multiCarets?.count == 2)
        harness.type("x")
        harness.textView.doCommand(by: #selector(NSResponder.deleteForward(_:)))
        harness.textView.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        harness.textView.paste(nil)
        harness.textView.cut(nil)
        #expect(harness.buffer.text == Self.text)
        #expect(harness.buffer.changeCount == 0)
        harness.textView.doCommand(by: #selector(NSResponder.moveRight(_:)))
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [1, 14])
        #expect(harness.buffer.selectNextOccurrence())
        #expect(harness.textView.multiCarets?.ranges.map(\.length) == [5, 5])
    }

    @Test func aLineActionActsOnThePrimaryCaretsLineOnly() {
        let harness = harness(carets: [8, 1])
        defer { harness.close() }
        #expect(harness.buffer.perform(.duplicate))
        #expect(harness.buffer.text == "alpha\nalpha\n  beta\ngamma\n")
        #expect(harness.textView.multiCarets == nil)
    }

    @Test func markedTextReturnsToThePrimaryCaret() {
        let harness = harness(carets: [0, 13])
        defer { harness.close() }
        harness.textView.setMarkedText(
            "e",
            selectedRange: NSRange(location: 1, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        #expect(harness.textView.multiCarets == nil)
        harness.textView.unmarkText()
        #expect(harness.buffer.text == Self.text.replacingOccurrences(of: "gamma", with: "egamma"))
    }

    @Test func onlyASingleOptionClickAddsACaret() throws {
        func event(_ flags: NSEvent.ModifierFlags, clicks: Int) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: clicks,
                pressure: 1
            ))
        }
        #expect(try EditorTextView.addsCaret(event(.option, clicks: 1)))
        #expect(try EditorTextView.addsCaret(event([.option, .capsLock], clicks: 1)))
        #expect(try !EditorTextView.addsCaret(event(.option, clicks: 2)))
        #expect(try !EditorTextView.addsCaret(event([.option, .shift], clicks: 1)))
        #expect(try !EditorTextView.addsCaret(event([], clicks: 1)))
    }
}
