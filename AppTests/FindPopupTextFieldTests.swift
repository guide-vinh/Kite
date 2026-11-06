import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Find in Files popup's AppKit fields (brief 30 fix round 2): an explicit height at every UI text size, and the
/// behaviour of the SwiftUI fields they replaced. Keys that need an active input context are sent as commands: real
/// key events stop before `interpretKeyEvents` in a test host that is not the active app.
@MainActor
struct FindPopupTextFieldTests {
    private static let settle = Duration.milliseconds(100)
    /// The type a field editor writes (`writablePasteboardTypes`).
    private static let plainText = NSPasteboard.PasteboardType("NSStringPboardType")

    // MARK: Height

    /// What cause D did by chance, forced: a field's font says another height and its layout runs again. The old
    /// `TextField` followed the measured height; this field keeps the explicit one.
    @Test(arguments: UITextSize.allCases)
    func theFieldsHaveTheirExplicitHeights(textSize: UITextSize) async throws {
        let scale = textSize.scale
        let hosted = try await FindPopupFieldWindow.make(scale: scale)
        defer { hosted.window.close() }
        let query = Layout.findPopupQueryTextHeight.height(at: scale)
        let glob = Layout.findPopupGlobTextHeight.height(at: scale)
        #expect(hosted.fields.map(\.frame.height) == [query, glob, glob])
        for field in hosted.fields {
            field.font = .systemFont(ofSize: 2 * (field.font?.pointSize ?? 0))
            field.invalidateIntrinsicContentSize()
        }
        hosted.window.contentView?.needsLayout = true
        hosted.window.layoutIfNeeded()
        try await Task.sleep(for: Self.settle)
        #expect(hosted.fields.map(\.frame.height) == [query, glob, glob])
    }

    /// The constants are AppKit's own measure of a line at each size, so no text is cut and nothing moved.
    @Test(arguments: UITextSize.allCases)
    func theHeightsAreALineOfTheFont(textSize: UITextSize) {
        let scale = textSize.scale
        let pairs = [
            (Typography.popupField.size, Layout.findPopupQueryTextHeight), (
                Typography.body.size,
                Layout.findPopupGlobTextHeight
            ),
        ]
        for (size, height) in pairs {
            let field = NSTextField(string: "Ag")
            field.isBordered = false
            field.font = .systemFont(ofSize: scale.textSize(size))
            #expect(field.intrinsicContentSize.height == height.height(at: scale), "\(field.font?.pointSize ?? 0)")
        }
    }

    @Test(arguments: UITextSize.allCases)
    func theFontsFollowTheTextSize(textSize: UITextSize) async throws {
        let scale = textSize.scale
        let hosted = try await FindPopupFieldWindow.make(scale: scale)
        defer { hosted.window.close() }
        let query = scale.textSize(Typography.popupField.size)
        let glob = scale.textSize(Typography.body.size)
        #expect(hosted.fields.map { $0.font?.pointSize } == [query, glob, glob])
        #expect(hosted.fields.allSatisfy { $0.textColor == .controlTextColor })
    }

    // MARK: Focus

    @Test func theQueryTakesTheKeyboardWithItsTextSelected() async throws {
        let hosted = try await FindPopupFieldWindow.make(query: "foo bar")
        defer { hosted.window.close() }
        #expect(hosted.focusedField === hosted.fields.first)
        #expect(hosted.editor?.selectedRange() == NSRange(location: 0, length: 7))
    }

    @Test func openingAgainBringsTheKeyboardBackToTheQuery() async throws {
        let hosted = try await FindPopupFieldWindow.make(query: "foo bar")
        defer { hosted.window.close() }
        hosted.window.makeFirstResponder(hosted.fields[1])
        #expect(await Poll.until { hosted.focusedField === hosted.fields[1] })
        hosted.popup.present()
        #expect(await Poll.until { hosted.focusedField === hosted.fields.first })
        #expect(hosted.editor?.selectedRange() == NSRange(location: 0, length: 7))
    }

    @Test func openingAgainWhileEditingKeepsTheCaret() async throws {
        let hosted = try await FindPopupFieldWindow.make(query: "foo bar")
        defer { hosted.window.close() }
        let caret = NSRange(location: 3, length: 0)
        hosted.editor?.setSelectedRange(caret)
        hosted.popup.present()
        try await Task.sleep(for: Self.settle)
        #expect(hosted.editor?.selectedRange() == caret)
    }

    @Test func closingGivesTheKeyboardBack() async throws {
        let hosted = try await ProjectSwitcherWindow.make()
        let contentView = try #require(hosted.window.contentView)
        #expect(await Poll.until { HostedEditor.firstTextView(in: contentView) != nil })
        let textView = try #require(HostedEditor.firstTextView(in: contentView))
        #expect(hosted.window.makeFirstResponder(textView))
        hosted.workspace.showFindInFiles()
        #expect(await Poll.until { (hosted.window.firstResponder as? NSTextView)?.isFieldEditor == true })
        hosted.workspace.findPopup.dismiss()
        #expect(hosted.window.firstResponder === textView)
        await hosted.close()
    }

    // MARK: Editing

    @Test func textBindsBothWays() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let editor = try #require(hosted.editor)
        editor.insertText("bar", replacementRange: NSRange(location: 0, length: 3))
        #expect(hosted.find.query == "bar")
        hosted.find.query = "baz"
        hosted.find.includeText = "*.md"
        hosted.find.excludeText = "docs/*"
        #expect(await Poll.until { hosted.fields.map(\.stringValue) == ["baz", "*.md", "docs/*"] })
        hosted.window.makeFirstResponder(hosted.fields[2])
        #expect(await Poll.until { hosted.focusedField === hosted.fields[2] })
        let glob = try #require(hosted.editor)
        glob.insertText("x", replacementRange: NSRange(location: 0, length: glob.string.utf16.count))
        #expect(hosted.find.excludeText == "x")
    }

    @Test func textFromOutsideLeavesTheCaretAtTheEnd() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        hosted.find.query = "abcdef"
        #expect(await Poll.until { hosted.editor?.string == "abcdef" })
        #expect(hosted.editor?.selectedRange() == NSRange(location: 6, length: 0))
    }

    /// The keypad's Enter is not one of `FindPopupKeys`: it arrives as the command and searches, as `.onSubmit` did.
    @Test func returnAsACommandSearches() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        await hosted.searcher.setOutcome(.success(ContentSearchResult(matches: [], isTruncated: false)))
        hosted.editor?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(await Poll.until { hosted.find.groups.isEmpty })
        #expect(hosted.popup.isPresented)
    }

    /// Through a private pasteboard: a test never touches the user's clipboard.
    @Test func selectAllCutCopyPasteAndUndoWorkOnTheQuery() async throws {
        let hosted = try await FindPopupFieldWindow.make(query: "foo bar")
        defer { hosted.window.close() }
        let editor = try #require(hosted.editor)
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        defer { pasteboard.releaseGlobally() }
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        editor.selectAll(nil)
        #expect(editor.selectedRange() == NSRange(location: 0, length: 7))
        editor.setSelectedRange(NSRange(location: 0, length: 3))
        #expect(editor.writeSelection(to: pasteboard, type: Self.plainText))
        #expect(pasteboard.string(forType: .string) == "foo")
        editor.setSelectedRange(NSRange(location: 7, length: 0))
        #expect(editor.readSelection(from: pasteboard, type: Self.plainText))
        #expect(hosted.find.query == "foo barfoo")
        #expect(!editor.isRichText)
        let undoManager = try #require(editor.undoManager)
        try await Task.sleep(for: Self.settle) // The undo group of the paste closes with the run loop's turn.
        undoManager.undo()
        #expect(editor.string == "foo bar")
    }

    // MARK: Input methods

    @Test func aViewModelUpdateDoesNotCancelAComposition() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let editor = try #require(hosted.editor)
        editor.setSelectedRange(NSRange(location: 3, length: 0))
        editor.setMarkedText(
            "ê",
            selectedRange: NSRange(location: 1, length: 0),
            replacementRange: editor.selectedRange()
        )
        #expect(editor.hasMarkedText())
        hosted.find.query = "other"
        try await Task.sleep(for: Self.settle)
        #expect(editor.hasMarkedText(), "the composition goes on")
        #expect(editor.string == "fooê")
        editor.unmarkText()
        editor.insertText("t", replacementRange: editor.selectedRange())
        #expect(hosted.find.query == "fooêt", "the composed text wins")
    }

    @Test func keysBelongToTheInputMethodWhileComposing() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let editor = try #require(hosted.editor)
        editor.setSelectedRange(NSRange(location: 3, length: 0))
        editor.setMarkedText(
            "e",
            selectedRange: NSRange(location: 1, length: 0),
            replacementRange: editor.selectedRange()
        )
        try hosted.window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(
            key: KeyEquivalent.escape.character,
            modifiers: []
        )))
        #expect(hosted.popup.isPresented)
    }

    // MARK: Keys

    @Test func tabGoesThroughTheFieldsInOrder() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let fields = hosted.fields
        for next in [1, 2, 0] {
            hosted.editor?.doCommand(by: #selector(NSResponder.insertTab(_:)))
            #expect(await Poll.until { hosted.focusedField === fields[next] })
        }
        for previous in [2, 1, 0] {
            hosted.editor?.doCommand(by: #selector(NSResponder.insertBacktab(_:)))
            #expect(await Poll.until { hosted.focusedField === fields[previous] })
        }
    }

    @Test func anyModifiersOnAnArrowMoveTheSelection() {
        let moves = CallRecorder<Int>()
        let keys = FindPopupKeys(move: { moves.record($0) }, confirm: { _ in }, cancel: {})
        #expect(keys.handle(key: KeyEquivalent.upArrow.character, modifiers: [.shift]))
        #expect(keys.handle(key: KeyEquivalent.downArrow.character, modifiers: [.command, .option]))
        #expect(moves.values == [-1, 1])
    }

    @Test func onlyCommandOrShiftKeepThePopupOpenOnReturn() {
        let confirms = CallRecorder<Bool>()
        let keys = FindPopupKeys(move: { _ in }, confirm: { confirms.record($0) }, cancel: {})
        for modifiers: NSEvent.ModifierFlags in [[], [.option], [.control], [.command], [.shift]] {
            #expect(keys.handle(key: KeyEquivalent.return.character, modifiers: modifiers))
        }
        #expect(confirms.values == [false, false, false, true, true])
    }

    @Test func otherKeysEditTheQuery() {
        let keys = FindPopupKeys(move: { _ in }, confirm: { _ in }, cancel: {})
        #expect(!keys.handle(key: "a", modifiers: []))
        #expect(!keys.handle(key: nil, modifiers: []))
    }

    // MARK: VoiceOver

    @Test func theFieldsHaveTheirLabelsAndPlaceholders() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let labels = ["find.field.label", "find.include.label", "find.exclude.label"]
        let placeholders = ["find.placeholder", "find.include.placeholder", "find.exclude.placeholder"]
        #expect(hosted.fields.map { $0.accessibilityLabel() } == labels.map(Self.string))
        #expect(hosted.fields.map(\.placeholderString) == placeholders.map(Self.string))
        for key in labels + placeholders {
            let vietnamese = try Self.vietnamese(key)
            #expect(!vietnamese.isEmpty && vietnamese != key)
        }
    }

    private static func string(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: "Search")
    }

    private static func vietnamese(_ key: String) throws -> String {
        let path = try #require(Bundle.main.path(
            forResource: "Search", ofType: "strings", inDirectory: nil, forLocalization: "vi"
        ))
        let table = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        return try #require(table[key])
    }
}
