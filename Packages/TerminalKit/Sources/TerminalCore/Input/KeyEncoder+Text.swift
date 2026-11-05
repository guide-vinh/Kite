import Foundation

/// Enter/Tab/Escape/Backspace, text keys (Control, Meta, composed Option text) and the keypad.
extension KeyEncoder {
    /// Enter, Tab, Escape and Backspace; Meta puts ESC in front of their normal bytes.
    static func editingKey(
        _ key: KeyCode,
        modifiers: KeyModifiers,
        meta: Bool,
        options: KeyEncodingOptions
    ) -> [UInt8] {
        let bytes: [UInt8]
        switch key {
        case .enter:
            bytes = carriageReturn(options)
        case .tab:
            bytes = modifiers.contains(.shift) ? InputByte.csi + [KeySequenceTable.backTabFinal] : [InputByte.tab]
        case .escape:
            bytes = [InputByte.esc]
        case .backspace:
            // Control+Backspace sends the other of DEL / BS, as macOS Terminal does.
            let sendsDelete = (options.backspace == .delete) != modifiers.contains(.control)
            bytes = [sendsDelete ? InputByte.delete : InputByte.backspace]
        default:
            bytes = []
        }
        return meta ? [InputByte.esc] + bytes : bytes
    }

    /// A text key. `base` has Shift applied, not Option/Control; `text` is what the layout produced.
    static func characterKey(_ base: Character, text: String?, modifiers: KeyModifiers, meta: Bool) -> [UInt8] {
        let control = modifiers.contains(.control)
        if meta {
            // Meta + Control: ESC + the Control byte. On a key without a Control code the Control is dropped and
            // ESC + the base character is sent (Lead decision, T9 fix round 1).
            let code = control ? controlCode(base) : nil
            return [InputByte.esc] + (code.map { [$0] } ?? Array(String(base).utf8))
        }
        if control {
            // Control wins over a composing Option side (Lead decision, T9 fix round 1): Ctrl-C / Ctrl-D keep working
            // while an Option key is held, so the Option is ignored and rule 7 applies (Control byte, else `text`).
            if let code = controlCode(base) {
                return [code]
            }
            return Array((text ?? "").utf8)
        }
        if modifiers.hasOption {
            // The composing Option side sends the composed text as given; nothing for a dead key.
            return Array((text ?? "").utf8)
        }
        return Array((text ?? String(base)).utf8)
    }

    /// The Control code of a base character: ASCII letters map to 0x01–0x1A, the rest per `controlSymbols`.
    static func controlCode(_ base: Character) -> UInt8? {
        if let ascii = base.asciiValue, base.isLetter {
            return ascii & InputByte.controlMask
        }
        return KeySequenceTable.controlSymbols[base]
    }

    /// A keypad key. With any modifier it is the numeric-mode character and either Option acts as Meta (keypad keys
    /// never compose).
    static func keypadKey(_ key: KeypadKey, modifiers: KeyModifiers, options: KeyEncodingOptions) -> [UInt8] {
        let modified = !modifiers.isEmpty
        if !modified, options.applicationKeypad, let final = KeySequenceTable.keypadApplicationFinals[key] {
            return InputByte.ss3 + [final]
        }
        if key == .enter {
            return modified
                ? editingKey(.enter, modifiers: modifiers, meta: modifiers.hasOption, options: options)
                : carriageReturn(options)
        }
        guard let character = KeySequenceTable.keypadCharacters[key] else {
            return []
        }
        return characterKey(character, text: String(character), modifiers: modifiers, meta: modifiers.hasOption)
    }

    /// CR, or CR LF in new-line mode (LNM).
    private static func carriageReturn(_ options: KeyEncodingOptions) -> [UInt8] {
        options.newLineMode ? [InputByte.carriageReturn, InputByte.lineFeed] : [InputByte.carriageReturn]
    }
}
