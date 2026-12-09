/// The Mac's line-editing keys as Terminal.app sends them by default (FIXBASICS, BASICS2 bug 4): ⌥← and ⌥→ move by
/// word (ESC b, ESC f), ⌥⌫ deletes the word before the cursor (ESC DEL); ⌘← and ⌘→ go to the line's start and end
/// (⌃A, ⌃E) and ⌘⌫ deletes to its start (⌃U, as iTerm2 and Ghostty send it). Readline, zsh's line editor, vim and
/// Claude Code's input read these bytes; the xterm form (`CSI 1 ; 3 D`) printed ";3D" at a zsh prompt. Only the key
/// with exactly that modifier (either Option) counts; any other combination is encoded as before.
enum MacEditingKeys {
    private static let wordLeft = UInt8(ascii: "b")
    private static let wordRight = UInt8(ascii: "f")
    /// ⌃A, ⌃E and ⌃U.
    private static let lineStart: UInt8 = 0x01
    private static let lineEnd: UInt8 = 0x05
    private static let deleteToLineStart: UInt8 = 0x15

    /// The bytes for `event`, or `nil` when it is not one of these keys.
    static func bytes(for event: KeyEvent) -> [UInt8]? {
        let modifiers = event.modifiers
        if modifiers == .command {
            return commandBytes(event.key)
        }
        guard modifiers.hasOption, modifiers.subtracting(.anyOption).isEmpty else {
            return nil
        }
        return optionBytes(event.key)
    }

    private static func commandBytes(_ key: KeyCode) -> [UInt8]? {
        switch key {
        case .left: [lineStart]
        case .right: [lineEnd]
        case .backspace: [deleteToLineStart]
        default: nil
        }
    }

    private static func optionBytes(_ key: KeyCode) -> [UInt8]? {
        switch key {
        case .left: [InputByte.esc, wordLeft]
        case .right: [InputByte.esc, wordRight]
        case .backspace: [InputByte.esc, InputByte.delete]
        default: nil
        }
    }
}
