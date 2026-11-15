import Foundation

/// A key press posted to the copy's PID: a virtual key code and modifiers. Menu shortcuts are read from the copy's
/// own menu items (AX `AXMenuItemCmdChar` / `AXMenuItemCmdVirtualKey` / `AXMenuItemCmdModifiers`), so the tool
/// follows whatever keymap preset the copy uses instead of hardcoding ⌘1 or ⌘T.
public struct KeyChord: Sendable, Equatable, CustomStringConvertible {
    public let keyCode: UInt16
    public let command: Bool
    public let shift: Bool
    public let option: Bool
    public let control: Bool

    public init(
        keyCode: UInt16,
        command: Bool = false,
        shift: Bool = false,
        option: Bool = false,
        control: Bool = false
    ) {
        self.keyCode = keyCode
        self.command = command
        self.shift = shift
        self.option = option
        self.control = control
    }

    public static let escape = KeyChord(keyCode: 53)
    public static let returnKey = KeyChord(keyCode: 36)
    public static let commandReturn = KeyChord(keyCode: 36, command: true)
    public static let backspace = KeyChord(keyCode: 51)
    /// → expands the selected folder row of an outline.
    public static let rightArrow = KeyChord(keyCode: 124)
    /// ⌃U: the shell's "kill line", to clear typed probe text in the terminal.
    public static let controlU = KeyChord(keyCode: 32, control: true)
    /// ⌃C: stops the L5 title script.
    public static let controlC = KeyChord(keyCode: 8, control: true)

    public var description: String {
        let mods = (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "")
        return "\(mods)key\(keyCode)"
    }

    /// AX `AXMenuItemCmdModifiers` bits: 1 shift, 2 option, 4 control, 8 = no command (command is implied otherwise).
    public static func fromMenu(cmdChar: String?, virtualKey: Int?, modifiers: Int) -> KeyChord? {
        let code: UInt16? = if let virtualKey, virtualKey > 0 {
            UInt16(virtualKey)
        } else {
            cmdChar.flatMap { keyCode(for: $0) }
        }
        guard let code else { return nil }
        return KeyChord(
            keyCode: code, command: modifiers & 8 == 0, shift: modifiers & 1 != 0, option: modifiers & 2 != 0,
            control: modifiers & 4 != 0
        )
    }

    /// ANSI US virtual key codes for the characters menu shortcuts use.
    public static func keyCode(for character: String) -> UInt16? {
        guard character.count == 1, let char = character.lowercased().first else { return nil }
        return ansi[char]
    }

    static let ansi: [Character: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
        "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25,
        "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38,
        "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "`": 50, " ": 49, "\r": 36,
    ]
}
