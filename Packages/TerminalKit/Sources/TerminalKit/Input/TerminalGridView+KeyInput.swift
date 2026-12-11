import AppKit
import TerminalCore

/// Keyboard input of the own terminal view (ADR 0031 D7, TE-IN-01/05/06): ⌘ keys are never sent and are left to the
/// main menu; keys the input method never composes are encoded at once; everything else goes through
/// `interpretKeyEvents` so IMEs (OpenKey, Telex, dead keys, Press-and-Hold) work as in an AppKit text view.
/// Shift-Return
/// sends a new line when `inputBehavior` says so and nothing is being composed (FR-TERM-28): ⌃J while Codex has the
/// foreground (`foregroundAgent`, CODEXNL), else ESC CR. Every byte leaves through
/// `onInput`; typed text is never logged.
extension TerminalGridView {
    override func keyDown(with event: NSEvent) {
        IMEDiag.log("keyDown \(event.keyCode) [\(event.characters ?? "")] current=\(NSTextInputContext.current === inputContext) fr=\(window?.firstResponder === self)")
        // TE-IN-05: a ⌘ combination is a menu key or nothing; it never reaches the program, except ⌘← ⌘→ ⌘⌫, the
        // Mac's line-editing keys, which no menu took (FIXBASICS, `MacEditingKeys`).
        if event.modifierFlags.contains(.command) {
            if !input.hasMarkedText, let key = TerminalKeyEventMapper.keyEvent(from: event),
               key.modifiers == .command, [.left, .right, .backspace].contains(key.key)
            {
                sendKey(key)
            }
            return
        }
        // While composing, the input method owns every key (Backspace, Escape and arrows edit the composition).
        if input.hasMarkedText {
            interpret(event)
            return
        }
        if TerminalShiftReturn.matches(event), inputBehavior().shiftReturnSendsNewline {
            input.forgetTyped()
            send(TerminalShiftReturn.newlineBytes(for: foregroundAgent()))
            return
        }
        let options = keyEncodingOptions()
        if let key = TerminalKeyEventMapper.keyEvent(from: event),
           TerminalKeyRouting.sendsDirectly(key, options: options)
        {
            sendKey(key, options: options)
            return
        }
        interpret(event)
    }

    /// Every key equivalent is declined, so each menu key of
    /// both keymap presets reaches the main menu; ⌘ keys that reach `keyDown` are dropped there.
    override func performKeyEquivalent(with _: NSEvent) -> Bool {
        false
    }

    /// Hands `event` to the input context, remembering it for `doCommand(by:)` until it is handled.
    private func interpret(_ event: NSEvent) {
        input.currentKeyEvent = event
        defer { input.currentKeyEvent = nil }
        interpretKeyEvents([event])
    }

    /// The encoding options for one keystroke: the emulator's modes now, plus the Option-as-Meta setting. Backspace and
    /// forward Delete keep their defaults (DEL, `CSI 3 ~`).
    func keyEncodingOptions() -> KeyEncodingOptions {
        let modes = engine.modes
        return KeyEncodingOptions(
            applicationCursorKeys: modes.applicationCursorKeys,
            applicationKeypad: modes.applicationKeypad,
            newLineMode: modes.lineFeedNewLine,
            optionAsMeta: keyOptions?.optionAsMeta.coreValue ?? optionAsMeta
        )
    }

    /// Encodes and sends one key; a Backspace that sent bytes moves the insertion point back one unit.
    func sendKey(_ key: KeyEvent, options: KeyEncodingOptions? = nil) {
        let bytes = KeyEncoder.encode(key, options: options ?? keyEncodingOptions())
        guard !bytes.isEmpty else {
            return
        }
        if key.key == .backspace {
            input.noteBackspace()
        } else {
            input.forgetTyped() // Return, an arrow, a control key: the line is no longer what was typed.
        }
        if key.key == .enter || key.key == .keypad(.enter) {
            onSubmitKey?(bytes) // G7: an agent turn is judged before the bytes reach the program.
        }
        send(bytes)
    }

    /// The only exit for input bytes; an empty encoding is not sent. Typed input (keys, IME text, paste) first
    /// returns a scrolled-up view to the live screen when `scrollsToBottomOnInput` is on (T11); focus and mouse
    /// reports pass `scrollsToBottom: false`.
    func send(_ bytes: [UInt8], scrollsToBottom: Bool = true) {
        guard !bytes.isEmpty else {
            return
        }
        if scrollsToBottom, keyOptions?.scrollsToBottomOnInput ?? scrollsToBottomOnInput {
            scrollViewportToBottom()
        }
        if scrollsToBottom {
            accessibilityNoteTypedInput() // typed input (not focus or mouse reports): its echo is not announced
        }
        onInput?(bytes)
    }
}
