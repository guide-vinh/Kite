import Foundation

/// Turns a key event plus the terminal's input modes into the bytes an xterm-compatible terminal sends
/// (ADR 0031 D7, TE-IN-04/06). Pure: no state, no platform types.
public enum KeyEncoder {
    /// Bytes to write to the PTY; `[]` when the event must not be sent (any other ⌘ combination, F0/F21+). The Mac's
    /// line-editing keys (⌥← ⌥→ ⌥⌫ ⌘← ⌘→ ⌘⌫) come first, as Terminal.app sends them (`MacEditingKeys`).
    public static func encode(_ event: KeyEvent, options: KeyEncodingOptions) -> [UInt8] {
        if let bytes = MacEditingKeys.bytes(for: event) {
            return bytes
        }
        let modifiers = event.modifiers
        if modifiers.contains(.command) {
            return []
        }
        switch event.key {
        case .up, .down, .left, .right, .home, .end:
            return cursorKey(event.key, modifiers: modifiers, options: options)
        case .insert, .forwardDelete, .pageUp, .pageDown:
            return tildeKey(event.key, modifiers: modifiers, options: options)
        case let .function(number):
            return functionKey(number, modifiers: modifiers)
        case .backspace, .tab, .enter, .escape:
            let meta = options.optionAsMeta.isMetaActive(for: modifiers)
            return editingKey(event.key, modifiers: modifiers, meta: meta, options: options)
        case let .keypad(key):
            return keypadKey(key, modifiers: modifiers, options: options)
        case let .character(base):
            let meta = options.optionAsMeta.isMetaActive(for: modifiers)
            return characterKey(base, text: event.text, modifiers: modifiers, meta: meta)
        }
    }

    // MARK: Modifier parameter

    /// xterm's m = 1 + bits (Shift 1, Alt 2, Control 4); either Option counts as Alt. nil when no bit is set.
    static func modifierParameter(_ modifiers: KeyModifiers) -> Int? {
        let bits = (modifiers.contains(.shift) ? KeySequenceTable.shiftBit : 0)
            + (modifiers.hasOption ? KeySequenceTable.altBit : 0)
            + (modifiers.contains(.control) ? KeySequenceTable.controlBit : 0)
        return bits == 0 ? nil : KeySequenceTable.modifierBase + bits
    }

    static func decimal(_ value: Int) -> [UInt8] {
        Array(String(value).utf8)
    }

    /// `CSI first ; m final`.
    static func modifiedCSI(first: Int, parameter: Int, final: UInt8) -> [UInt8] {
        InputByte.csi + decimal(first) + [InputByte.parameterSeparator] + decimal(parameter) + [final]
    }

    // MARK: Cursor, tilde and function keys

    private static func cursorKey(_ key: KeyCode, modifiers: KeyModifiers, options: KeyEncodingOptions) -> [UInt8] {
        guard let final = KeySequenceTable.cursorFinals[key] else {
            return []
        }
        if let parameter = modifierParameter(modifiers) {
            return modifiedCSI(first: KeySequenceTable.modifierBase, parameter: parameter, final: final)
        }
        return (options.applicationCursorKeys ? InputByte.ss3 : InputByte.csi) + [final]
    }

    private static func tildeKey(_ key: KeyCode, modifiers: KeyModifiers, options: KeyEncodingOptions) -> [UInt8] {
        guard let number = KeySequenceTable.tildeNumbers[key] else {
            return []
        }
        let parameter = modifierParameter(modifiers)
        if key == .forwardDelete, options.forwardDelete == .delete, parameter == nil {
            return [InputByte.delete]
        }
        return tildeSequence(number, parameter: parameter)
    }

    /// `CSI n ~` or `CSI n ; m ~`.
    private static func tildeSequence(_ number: Int, parameter: Int?) -> [UInt8] {
        guard let parameter else {
            return InputByte.csi + decimal(number) + [InputByte.tilde]
        }
        return modifiedCSI(first: number, parameter: parameter, final: InputByte.tilde)
    }

    private static func functionKey(_ number: Int, modifiers: KeyModifiers) -> [UInt8] {
        guard KeySequenceTable.functionKeyRange.contains(number) else {
            return []
        }
        let parameter = modifierParameter(modifiers)
        if let final = KeySequenceTable.ss3FunctionFinals[number] {
            guard let parameter else {
                return InputByte.ss3 + [final]
            }
            return modifiedCSI(first: KeySequenceTable.modifierBase, parameter: parameter, final: final)
        }
        guard let tildeNumber = KeySequenceTable.functionTildeNumbers[number] else {
            return []
        }
        return tildeSequence(tildeNumber, parameter: parameter)
    }
}
