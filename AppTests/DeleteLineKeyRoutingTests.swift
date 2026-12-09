import AppKit
import Carbon.HIToolbox
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// ⌘⌫ with real key events (`RealKeyEvent`): JetBrains's Delete Line is the focused editor's key command
/// (`EditorLineKeyCommands`) and File > Move to Trash is the only main-menu item with ⌘⌫, so the key deletes the line
/// with editor focus (the menu never sees it), trashes only with tree focus, and the terminal view declines it. In
/// Kite classic Delete Line is unbound and ⌘⌫ in the editor keeps the text view's delete-to-line-start.
@MainActor
struct DeleteLineKeyRoutingTests {
    private static let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
    private static let classic = ShortcutRegistry.keymap(for: .kiteClassic)
    private static let text = "keep\nremove me\nlast\n"
    /// ⌃U, what the terminal sends for ⌘⌫ (FR-TERM-34a).
    private static let deleteToLineStart: UInt8 = 0x15

    /// A hosted editor with `keymap`'s editor key commands, the caret inside "remove me".
    private func hostedEditor(
        _ keymap: Keymap, sibling: NSView? = nil
    ) async throws -> (EditorFixture, HostedKeyCommandEditor) {
        let fixture = EditorFixture()
        let document = try await fixture.openFile(Self.text)
        let hosted = try HostedKeyCommandEditor(
            document: document, editor: fixture.editor,
            commands: EditorLineKeyCommands.commands(for: document.buffer, keymap: keymap), sibling: sibling
        )
        hosted.textView.setSelectedRange(NSRange(location: ("keep\nremove" as NSString).length, length: 0))
        return (fixture, hosted)
    }

    private static var commandDelete: Shortcut {
        Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
    }

    @Test func jetBrainsBindsDeleteLineToCommandDeleteInTheEditorOnly() {
        #expect(Self.jetBrains.shortcut(for: .deleteLine) == Self.commandDelete)
        #expect(Self.jetBrains.shortcut(for: .moveToTrash) == Self.commandDelete)
        #expect(ShortcutRegistry.context(of: .deleteLine) == .editor)
        #expect(ShortcutRegistry.context(of: .moveToTrash) == .fileTree)
        #expect(Self.classic.shortcut(for: .deleteLine) == nil)
        #expect(EditorLineKeyCommands.commands(for: EditorBuffer(text: ""), keymap: Self.classic).isEmpty)
    }

    @Test func editorFocusDeletesTheLineBeforeTheMenu() async throws {
        let (_, hosted) = try await hostedEditor(Self.jetBrains)
        defer { hosted.window.close() }
        #expect(hosted.window.makeFirstResponder(hosted.textView))
        // AppKit offers the key to the key window's views before the main menu: the editor takes it there.
        #expect(try hosted.textView.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        #expect(hosted.textView.string == "keep\nlast\n")
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: false, terminalFocused: false, editorFocused: true, hasSelection: true
        ), "with editor focus Move to Trash is disabled anyway")
    }

    @Test func withAnotherViewFocusedTheEditorDoesNotTakeTheKey() async throws {
        let tree = FocusableView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        let (_, hosted) = try await hostedEditor(Self.jetBrains, sibling: tree)
        defer { hosted.window.close() }
        #expect(hosted.window.makeFirstResponder(tree))
        #expect(try !hosted.textView.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        #expect(hosted.textView.string == Self.text)
        #expect(TrashCommandRouter.isEnabled(
            treeFocused: true, terminalFocused: false, editorFocused: false, hasSelection: true
        ), "with tree focus Move to Trash is enabled")
    }

    @Test func moveToTrashIsTheOnlyMenuItemWithCommandDeleteAndDeleteLineHasNone() async throws {
        let matching = try await MainMenuProbe.items(for: Self.commandDelete)
        #expect(matching.map(\.title) == [String(localized: "contextMenu.moveToTrash", table: "Workspace")])
        let deleteLine = try await MainMenuProbe.allItems().filter {
            $0.title == String(localized: "editor.menu.deleteLine", table: "Editor")
        }
        #expect(deleteLine.count == 1)
        #expect(deleteLine.first?.keyEquivalent.isEmpty == true)
    }

    /// The terminal view (`TerminalGridView`) declines ⌘⌫, so the menu gets it first, and in `keyDown` sends ⌃U only,
    /// the shell's delete to the line start as in Terminal.app (FR-TERM-34a, FIXBASICS): no DEL, and not the editor's
    /// Delete Line. Both keyboard modes are covered in TerminalKit (`TerminalMenuKeyEquivalentTests`,
    /// `GridMenuKeyEquivalentTests`) and `GridTerminalKeymapDeclineTests`.
    @Test
    func terminalViewDeclinesCommandDelete() throws {
        let terminal = try HostedEngineTerminal()
        defer { terminal.window.close() }
        let event = try RealKeyEvent.keyDown(for: Self.commandDelete)
        #expect(!terminal.view.performKeyEquivalent(with: event))
        terminal.view.keyDown(with: event)
        #expect(terminal.sentBytes == [Self.deleteToLineStart], "bytes: \(terminal.sentBytes)")
    }

    @Test func classicKeepsDeleteToLineStartInTheEditor() async throws {
        let (_, hosted) = try await hostedEditor(Self.classic)
        defer { hosted.window.close() }
        hosted.window.makeKeyAndOrderFront(nil) // As in `TrashShortcutRoutingTests`: the text view interprets the key.
        #expect(hosted.window.makeFirstResponder(hosted.textView))
        #expect(try !hosted.textView.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        // The key the menu and the editor declined goes to the text view's `keyDown`. A `CGEvent`-built event has no
        // window, so the text view does not interpret it; this one is addressed to the editor's window (as in
        // `TrashShortcutRoutingTests`), with what the ⌫ key types.
        let typedDelete = String(utf16CodeUnits: [unichar(NSDeleteCharacter)], count: 1)
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: hosted.window.windowNumber, context: nil, characters: typedDelete,
            charactersIgnoringModifiers: typedDelete, isARepeat: false, keyCode: UInt16(kVK_Delete)
        ))
        #expect(!hosted.textView.performKeyEquivalent(with: event))
        hosted.textView.keyDown(with: event)
        #expect(hosted.textView.string == "keep\n me\nlast\n")
    }
}

/// A real `CodeEditorView` for an open document with the given key commands, hosted offscreen; a `sibling` (a view
/// the test gives the keyboard instead) sits in its bottom-left corner.
@MainActor
private struct HostedKeyCommandEditor {
    let window: NSWindow
    let textView: NSTextView

    init(document: EditorDocument, editor: EditorViewModel, commands: [EditorKeyCommand], sibling: NSView?) throws {
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        let view = CodeEditorView(
            buffer: document.buffer,
            configuration: editor.configuration(for: document, palette: palette),
            keyCommands: commands
        )
        window = HostingWindowFactory.makeWindow(
            with: view.overlay(alignment: .bottomLeading) { sibling.map(HostedViewSlot.init(view:)) },
            size: HostedEditor.size
        )
        window.displayIfNeeded()
        let contentView = try #require(window.contentView)
        textView = try #require(HostedEditor.firstTextView(in: contentView))
    }
}
