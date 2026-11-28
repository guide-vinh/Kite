import AppKit
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// Real key events (built from the keyboard layout, `RealKeyEvent`) against the keymap's keys:
/// - every shifted shortcut of both presets matches an AppKit menu item set up from it (⌃⇧=, ⇧F6, ⌥⇧↑, ⇧⌘O, ...),
///   and the editor's key commands match theirs (⌃⇧Tab);
/// - with a terminal view (either engine) as first responder of the key window, `NSApp.sendEvent` delivers the hosted
///   app's menu keys to the main menu (the action runs) and the shell gets no bytes, while a plain letter reaches the
///   shell;
/// - ⌘⌫ matches exactly one main-menu item, Move to Trash, which is disabled without tree focus.
@MainActor
@Suite(.serialized)
struct KeymapKeyDispatchTests {
    /// Every binding with Shift in either preset, global ones as menu items, editor ones as key commands.
    private static var shiftedBindings: [ShortcutBinding] {
        KeymapPreset.allCases.flatMap { ShortcutRegistry.keymap(for: $0).bindings }
            .filter { $0.shortcut.modifiers.contains(.shift) }
    }

    @Test func everyShiftedMenuShortcutMatchesItsRealKeyEvent() throws {
        let global = Self.shiftedBindings.filter { $0.context != .editor }
        #expect(global.count >= 10, "⇧⌘G ⇧⌘] ⇧⌘[ ⇧⌘O ⇧⌘F ⇧⌘A ⇧⌘P ⌃⇧= ⌃⇧- ⌃⇧0 ⇧F6 ⌥⇧↑ ⌥⇧↓")
        try Self.expectMenuItemsMatch(global)
    }

    /// ⌥F12 (JetBrains Terminal tool window) and ⌃` (Kite classic): an AppKit menu item set up from the keymap (as
    /// SwiftUI's `.keyboardShortcut` and the hidden alias items do) gets the key and matches the real key event.
    @Test func terminalToolWindowKeysMatchTheirRealKeyEvents() throws {
        let bindings = KeymapPreset.allCases.flatMap { ShortcutRegistry.keymap(for: $0).bindings }
            .filter { $0.action == .showTerminalToolWindow }
        #expect(bindings.map { $0.shortcut.displayText() } == ["⌥F12", "⌃backtick"])
        let f12 = try #require(bindings.first)
        #expect(f12.shortcut.menuKeyEquivalent.unicodeScalars.first?.value == UInt32(NSF12FunctionKey))
        #expect(f12.shortcut.modifierFlags == .option)
        try Self.expectMenuItemsMatch(bindings)
    }

    private static func expectMenuItemsMatch(_ bindings: [ShortcutBinding]) throws {
        for binding in bindings {
            let menu = NSMenu()
            let recorder = MenuActionRecorder()
            let item = NSMenuItem(
                title: "item", action: #selector(MenuActionRecorder.record(_:)),
                keyEquivalent: binding.shortcut.menuKeyEquivalent
            )
            item.keyEquivalentModifierMask = binding.shortcut.modifierFlags
            item.target = recorder
            menu.addItem(item)
            let event = try RealKeyEvent.keyDown(for: binding.shortcut)
            #expect(menu.performKeyEquivalent(with: event), "\(binding.action) \(binding.shortcut.displayText())")
            #expect(recorder.calls == 1, "\(binding.action)")
        }
    }

    /// The tree's ⇧F6 (JetBrains Rename) read the way SwiftUI's `onKeyPress` reports it: the key and its modifiers.
    @Test func shiftF6IsTheTreeRenameKey() throws {
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let rename = try #require(keymap.shortcut(for: .renameItem))
        let event = try RealKeyEvent.keyDown(for: rename)
        let key = try #require(event.charactersIgnoringModifiers?.first)
        var modifiers: EventModifiers = []
        if event.modifierFlags.contains(.shift) {
            modifiers.insert(.shift)
        }
        #expect(event.modifierFlags.intersection([.command, .option, .control]).isEmpty)
        #expect(FileTreeKeyAction.action(key: KeyEquivalent(key), modifiers: modifiers, keymap: keymap) == .rename)
    }

    /// ⌃⇧Tab (both presets) reaches the editor's key command through the real text view.
    @Test func shiftedEditorKeyCommandsMatchTheirRealKeyEvents() async throws {
        let editorBindings = Self.shiftedBindings.filter { $0.context == .editor }
        #expect(!editorBindings.isEmpty)
        for binding in editorBindings {
            let fired = CallRecorder<ShortcutAction>()
            let command = EditorKeyCommand(key: binding.shortcut.key, modifiers: binding.shortcut.modifierFlags) {
                fired.record(binding.action)
            }
            let hosted = try await HostedKeyEditor(commands: [command])
            defer { hosted.window.close() }
            #expect(try hosted.textView.performKeyEquivalent(with: RealKeyEvent.keyDown(for: binding.shortcut)))
            #expect(fired.values == [binding.action], "\(binding.shortcut.displayText())")
        }
    }

    /// ⌘⌫ matches one main-menu item only, Move to Trash; without tree focus it is disabled, so the main menu
    /// declines the key and AppKit passes it to the focused view (`TrashShortcutRoutingTests`).
    @Test func commandDeleteMatchesOnlyMoveToTrash() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let shortcut = try #require(keymap.shortcut(for: .moveToTrash))
        let matching = try await MainMenuProbe.items(for: shortcut)
        #expect(matching.map(\.title) == [String(localized: "contextMenu.moveToTrash", table: "Workspace")])
        let trash = try #require(matching.first)
        trash.menu?.update()
        #expect(!trash.isEnabled)
        let mainMenu = try #require(NSApp.mainMenu)
        #expect(try !mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
    }

    /// The real application dispatch (`NSApp.sendEvent`) of Kite classic's menu keys (x1a2: the hosted app is switched
    /// to it and back, as JetBrains' ⌃⇧= / ⌃⇧- zoom keys are taken off the items while a terminal has focus,
    /// FR-TERM-34), with each engine's real
    /// terminal view (SwiftTerm's, Kite's `TerminalGridView`) as its window's first responder: each key runs its menu
    /// item (its target swapped for a recorder), and the shell gets no bytes. Limitation (round A1 report): the test
    /// host is not the active app, so it has no key window and `NSApp.sendEvent` cannot deliver an unconsumed key to
    /// the terminal: the terminal half is the view's own `performKeyEquivalent` declining each key (as in
    /// `TerminalMenuKeyEquivalentTests` / `GridMenuKeyEquivalentTests`), and a plain letter given to its `keyDown`
    /// shows the recorder is live.
    @Test(arguments: TerminalEngineChoice.allCases)
    func menuKeysWithTerminalFocusRunTheMenuAndSendNoBytes(engine: TerminalEngineChoice) async throws {
        let original = try await MainMenuProbe.usePreset(.kiteClassic)
        let keymap = try await MainMenuProbe.appKeymap()
        #expect(keymap.preset == .kiteClassic)
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        let actions: [ShortcutAction] = [
            .codeFontBigger,
            .codeFontSmaller,
            .quickOpen,
            .findAction,
            .openFolder,
            .openFile,
            .newTerminalTab,
            .newAISession,
        ]
        for action in actions {
            let shortcut = try #require(keymap.shortcut(for: action))
            #expect(try await MainMenuProbe.items(for: shortcut).count == 1, "\(action)")
            // The item AppKit's search will match: one read before pending SwiftUI menu updates are applied can be
            // replaced by the search itself, and the recorder then sits on a detached item (brief 41 B2).
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            let recorder = MenuActionRecorder()
            let restore = recorder.swap(into: item)
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
            restore()
            let detached = item.menu == nil
            #expect(recorder.calls == 1, "\(engine) \(action) \(shortcut.displayText()), item detached: \(detached)")
            #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)), "\(action)")
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
        let letter = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: terminal.window.windowNumber, context: nil, characters: "a", charactersIgnoringModifiers: "a",
            isARepeat: false, keyCode: 0
        ))
        terminal.view.keyDown(with: letter)
        #expect(terminal.sentBytes == Array("a".utf8), "\(engine): the view records what reaches it: it is live")
        try await MainMenuProbe.usePreset(original)
    }

    /// Window > Go to Project 1…9 (⌥⌘1…⌥⌘9, the project rail) from the hosted app's keymap, with each engine's real
    /// terminal view first responder: each real key event has exactly one main-menu item, `NSApp.sendEvent` runs it
    /// (target swapped for a recorder, which also enables it: the test host has no project window), and the view
    /// declines the key with no bytes to the shell.
    @Test(arguments: TerminalEngineChoice.allCases)
    func goToProjectKeysReachTheMenuNotTheTerminal(engine: TerminalEngineChoice) async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        for action in ShortcutAction.goToProjectActions {
            let shortcut = try #require(keymap.shortcut(for: action), "\(action)")
            #expect(try await MainMenuProbe.items(for: shortcut).count == 1, "\(action)")
            let recorder = MenuActionRecorder()
            let restore = try recorder.swap(into: MainMenuProbe.upToDateItem(for: shortcut))
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
            restore()
            #expect(recorder.calls == 1, "\(engine) \(action)")
            #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)), "\(action)")
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
    }
}

/// A real EditorKit `CodeEditorView` with the given key commands, its text view first responder.
@MainActor
private struct HostedKeyEditor {
    let window: NSWindow
    let textView: NSTextView

    init(commands: [EditorKeyCommand]) async throws {
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        let fixture = EditorFixture()
        let document = try await fixture.openFile("line\n")
        let view = CodeEditorView(
            buffer: document.buffer,
            configuration: fixture.editor.configuration(for: document, palette: palette),
            keyCommands: commands
        )
        window = HostingWindowFactory.makeWindow(with: view, size: HostedEditor.size)
        window.displayIfNeeded()
        let contentView = try #require(window.contentView)
        textView = try #require(HostedEditor.firstTextView(in: contentView))
        #expect(window.makeFirstResponder(textView))
    }
}
