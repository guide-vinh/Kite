import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 31 fix round 1 (F4): the keyboard goes back to the view that had it. Recent Files gives it back on esc (it
/// installed no focus restorer before); the project switcher opened over Recent Files gives it back to the view that
/// had it before Recent Files, not to the window; and a card's field never remembers a field editor (the window's
/// shared one), but the field behind it or what that field remembered.
@MainActor
struct PopupFocusRestoreTests {
    private static let cancel = #selector(NSResponder.cancelOperation(_:))

    /// The editor's text view with the keyboard, in the real project window.
    private func hostedWithEditorFocused() async throws -> (ProjectSwitcherWindow, NSTextView) {
        let hosted = try await ProjectSwitcherWindow.make()
        let contentView = try #require(hosted.window.contentView)
        #expect(await Poll.until { HostedEditor.firstTextView(in: contentView) != nil })
        let textView = try #require(HostedEditor.firstTextView(in: contentView))
        #expect(hosted.window.makeFirstResponder(textView))
        return (hosted, textView)
    }

    /// The field of the card driven by `model`, once it edits with the keyboard.
    private func field(
        of model: AnyObject, in hosted: ProjectSwitcherWindow
    ) async throws -> (NSTextField, NSTextView) {
        var found: (FocusOnAppearTextField, NSTextView)?
        _ = await Poll.until {
            guard let contentView = hosted.window.contentView else {
                return false
            }
            found = Self.fields(in: contentView).lazy.compactMap { field in
                guard let coordinator = field.delegate as? QuickOpenField.Coordinator,
                      coordinator.viewModel as AnyObject === model,
                      let editor = field.currentEditor() as? NSTextView, hosted.window.firstResponder === editor
                else {
                    return nil
                }
                return (field, editor)
            }.first
            return found != nil
        }
        let (field, editor) = try #require(found, "the card's field has the keyboard")
        return (field, editor)
    }

    private func sendEsc(_ field: NSTextField, _ editor: NSTextView) throws -> Bool {
        let delegate = try #require(field.delegate as? QuickOpenField.Coordinator)
        return delegate.control(field, textView: editor, doCommandBy: Self.cancel)
    }

    @Test func recentFilesGivesTheKeyboardBackOnEsc() async throws {
        let (hosted, textView) = try await hostedWithEditorFocused()
        hosted.workspace.showRecentFiles()
        let (field, editor) = try await field(of: hosted.workspace.quickOpen, in: hosted)
        #expect(hosted.window.firstResponder !== textView, "the card's field took the keyboard")
        #expect(try sendEsc(field, editor))
        #expect(!hosted.workspace.quickOpen.isPresented)
        #expect(hosted.window.firstResponder === textView, "the editor has the keyboard again, not the window")
        await hosted.close()
    }

    @Test func theSwitcherOverRecentFilesGivesTheKeyboardBackToTheEditor() async throws {
        let (hosted, textView) = try await hostedWithEditorFocused()
        hosted.workspace.showRecentFiles()
        _ = try await field(of: hosted.workspace.quickOpen, in: hosted)
        hosted.open()
        #expect(!hosted.workspace.quickOpen.isPresented, "⌃⌘P closed Recent Files")
        let (field, editor) = try await field(of: hosted.viewModel, in: hosted)
        #expect(try sendEsc(field, editor))
        #expect(!hosted.viewModel.isPresented)
        #expect(hosted.window.firstResponder === textView, "back to the editor, not to the window or a field editor")
        await hosted.close()
    }

    // MARK: The field alone

    private func window() -> (NSWindow, NSView, FocusableView) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: .titled, backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let content = window.contentView ?? NSView()
        let previous = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        content.addSubview(previous)
        #expect(window.makeFirstResponder(previous))
        return (window, content, previous)
    }

    private func cardField(y: CGFloat) -> FocusOnAppearTextField {
        let field = FocusOnAppearTextField(string: "")
        field.frame = NSRect(x: 0, y: y, width: 100, height: 22)
        return field
    }

    /// One card replacing another: the second field finds the first's field editor as first responder and remembers
    /// what the first field took the keyboard from.
    @Test func aCardsFieldEditorIsNeverRemembered() {
        let (window, content, previous) = window()
        defer { window.close() }
        let first = cardField(y: 20)
        content.addSubview(first)
        #expect(window.firstResponder === first.currentEditor(), "the first field edits with the field editor")
        let second = cardField(y: 60)
        content.addSubview(second)
        #expect(window.firstResponder === second.currentEditor())
        second.restorePreviousFocus()
        #expect(window.firstResponder === previous, "not the shared field editor, not the first field")
    }

    /// A plain text field being edited (a SwiftUI `TextField`) had the keyboard: the field itself is remembered and
    /// edits again afterwards.
    @Test func behindAPlainFieldsEditorThatFieldIsRemembered() throws {
        let (window, content, _) = window()
        defer { window.close() }
        let plain = NSTextField(string: "")
        plain.frame = NSRect(x: 0, y: 20, width: 100, height: 22)
        content.addSubview(plain)
        #expect(window.makeFirstResponder(plain))
        #expect(window.firstResponder === plain.currentEditor())
        let card = cardField(y: 60)
        content.addSubview(card)
        #expect(window.firstResponder === card.currentEditor())
        card.restorePreviousFocus()
        let editor = try #require(window.firstResponder as? NSTextView)
        #expect(editor.delegate === plain, "the plain field edits again")
        #expect(plain.currentEditor() === editor)
    }

    /// MAINWAIT: the field edits with its own field editor, which checks nothing (text checking pending on resign made
    /// AppKit wait on main for the data detectors scanner), and typed text still gives the keyboard back on close.
    @Test func typedTextStillGivesTheKeyboardBackWithoutTextChecking() throws {
        let (window, content, previous) = window()
        defer { window.close() }
        let field = cardField(y: 20)
        content.addSubview(field)
        let editor = try #require(field.currentEditor() as? NSTextView)
        #expect(window.firstResponder === editor)
        #expect(editor !== window.fieldEditor(false, for: nil), "not the window's shared field editor")
        #expect(editor.enabledTextCheckingTypes == 0)
        #expect(!editor.isContinuousSpellCheckingEnabled && !editor.isGrammarCheckingEnabled)
        #expect(!editor.isAutomaticTextCompletionEnabled && !editor.isAutomaticDataDetectionEnabled)
        editor.insertText("main 12 Harbor Street", replacementRange: editor.selectedRange())
        #expect(field.stringValue == "main 12 Harbor Street")
        field.restorePreviousFocus()
        #expect(window.firstResponder === previous)
    }

    private static func fields(in root: NSView) -> [FocusOnAppearTextField] {
        var found: [FocusOnAppearTextField] = []
        if let field = root as? FocusOnAppearTextField {
            found.append(field)
        }
        for subview in root.subviews {
            found += fields(in: subview)
        }
        return found
    }
}
