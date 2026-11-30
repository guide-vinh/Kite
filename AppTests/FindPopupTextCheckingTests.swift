import AppKit
@testable import Kite
import Testing

/// MAINWAIT for Find in Files: each of its fields edits with its own field editor, which checks nothing (text checking
/// pending on resign made AppKit wait on main for the data detectors scanner), as `QueryFieldEditor` does for the
/// cards' query fields.
@MainActor
struct FindPopupTextCheckingTests {
    @Test func everyFieldEditsWithoutTextCheckingAndTypedTextStillBinds() async throws {
        let hosted = try await FindPopupFieldWindow.make()
        defer { hosted.window.close() }
        let shared = hosted.window.fieldEditor(false, for: nil)
        var editors: [NSTextView] = []
        for (index, field) in hosted.fields.enumerated() {
            hosted.window.makeFirstResponder(field)
            #expect(await Poll.until { hosted.focusedField === field })
            let editor = try #require(hosted.editor)
            let label = Comment(rawValue: "field \(index)")
            #expect(editor !== shared, "\(label): not the window's shared field editor")
            #expect(!editors.contains { $0 === editor }, "\(label): its own field editor")
            editors.append(editor)
            #expect(editor.enabledTextCheckingTypes == 0, label)
            #expect(!editor.isContinuousSpellCheckingEnabled && !editor.isGrammarCheckingEnabled, label)
            #expect(!editor.isAutomaticTextCompletionEnabled && !editor.isAutomaticDataDetectionEnabled, label)
            #expect(!editor.isAutomaticSpellingCorrectionEnabled && editor.inlinePredictionType == .no, label)
            let all = NSRange(location: 0, length: editor.string.utf16.count)
            editor.insertText("main 12 Harbor Street", replacementRange: all)
        }
        #expect(hosted.find.query == "main 12 Harbor Street")
        #expect(hosted.find.includeText == "main 12 Harbor Street")
        #expect(hosted.find.excludeText == "main 12 Harbor Street")
    }

    @Test func typedTextStillGivesTheKeyboardBackOnClose() async throws {
        let hosted = try await ProjectSwitcherWindow.make()
        let contentView = try #require(hosted.window.contentView)
        #expect(await Poll.until { HostedEditor.firstTextView(in: contentView) != nil })
        let textView = try #require(HostedEditor.firstTextView(in: contentView))
        #expect(hosted.window.makeFirstResponder(textView))
        hosted.workspace.showFindInFiles()
        #expect(await Poll.until { (hosted.window.firstResponder as? NSTextView)?.isFieldEditor == true })
        let editor = try #require(hosted.window.firstResponder as? NSTextView)
        #expect(editor.enabledTextCheckingTypes == 0)
        editor.insertText("main 12 Harbor Street", replacementRange: editor.selectedRange())
        hosted.workspace.findPopup.dismiss()
        #expect(hosted.window.firstResponder === textView)
        await hosted.close()
    }
}
