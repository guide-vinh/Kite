import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The keyboard flow through the real field: the card in the real project window (`ProjectWindowContent`), typing
/// through the field's delegate, ↑ ↓ ↩ esc through `control(_:textView:doCommandBy:)`, and the keyboard going back to
/// the view that had it.
@MainActor
struct ProjectSwitcherKeyboardTests {
    private typealias Fixture = ProjectSwitcherFixture

    private func hosted() async throws -> (ProjectSwitcherWindow, NSTextField, NSTextView, FocusableView) {
        let previous = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        let hosted = try await ProjectSwitcherWindow.make(sibling: previous)
        #expect(await Poll.until { previous.window === hosted.window }, "the view joined the window")
        #expect(hosted.window.makeFirstResponder(previous))
        hosted.open()
        #expect(await Poll.until { hosted.fieldEditor() != nil }, "the field took the keyboard")
        let field = try #require(hosted.field())
        return try (hosted, field, #require(hosted.fieldEditor()), previous)
    }

    private func send(_ selector: Selector, _ field: NSTextField, _ editor: NSTextView) throws -> Bool {
        let delegate = try #require(field.delegate as? QuickOpenField.Coordinator)
        return delegate.control(field, textView: editor, doCommandBy: selector)
    }

    private func type(_ text: String, _ field: NSTextField) throws {
        let delegate = try #require(field.delegate as? QuickOpenField.Coordinator)
        field.stringValue = text
        delegate.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
    }

    @Test func typingArrowsAndReturnSwitch() async throws {
        let (hosted, field, editor, _) = try await hosted()
        let viewModel = hosted.viewModel
        #expect(viewModel.selectedRow?.url == Fixture.web)
        #expect(try send(#selector(NSResponder.moveDown(_:)), field, editor))
        #expect(viewModel.selectedRow?.url == Fixture.term)
        #expect(try send(#selector(NSResponder.moveUp(_:)), field, editor))
        #expect(viewModel.selectedRow?.url == Fixture.web)
        try type("swt", field)
        #expect(viewModel.query == "swt")
        #expect(viewModel.rows.map(\.url) == [Fixture.term])
        #expect(try send(#selector(NSResponder.insertNewline(_:)), field, editor))
        #expect(!viewModel.isPresented)
        #expect(hosted.fixture.windows.switches == [.init(target: Fixture.term, source: SnapshotProject.root)])
        await hosted.close()
    }

    @Test func escClosesAndGivesTheKeyboardBack() async throws {
        let (hosted, field, editor, previous) = try await hosted()
        #expect(try send(#selector(NSResponder.cancelOperation(_:)), field, editor))
        #expect(!hosted.viewModel.isPresented)
        #expect(hosted.window.firstResponder === previous)
        #expect(hosted.fixture.windows.switches.isEmpty)
        #expect(await Poll.until { hosted.field() == nil }, "the card is gone")
        await hosted.close()
    }

    @Test func returnOnTheSelectedOpenProjectGivesTheKeyboardBackToo() async throws {
        let (hosted, field, editor, previous) = try await hosted()
        #expect(try send(#selector(NSResponder.insertNewline(_:)), field, editor))
        #expect(hosted.window.firstResponder === previous, "the window is as the user left it when they come back")
        await hosted.close()
    }

    @Test func commandDeleteThroughTheDelegateRemovesARecentOnlyWithAnEmptyField() async throws {
        let (hosted, field, editor, _) = try await hosted()
        let viewModel = hosted.viewModel
        let delete = #selector(NSResponder.deleteToBeginningOfLine(_:))
        #expect(try !send(delete, field, editor), "on an open project the text keeps the key")
        viewModel.moveSelection(by: 4)
        #expect(viewModel.selectedRow?.url == Fixture.gone)
        #expect(try send(delete, field, editor))
        #expect(hosted.fixture.source.removed == [Fixture.gone])
        await hosted.close()
    }

    /// The other cards' field models keep the default: ⌘⌫ deletes text there.
    @Test func otherCardsLeaveTheKeyToTheText() {
        let model: any QuickOpenFieldModel = GoToLineViewModel()
        #expect(!model.deleteToBeginningOfLine())
    }
}
