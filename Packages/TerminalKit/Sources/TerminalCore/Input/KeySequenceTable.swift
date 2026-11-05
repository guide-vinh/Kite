import Foundation

/// Final bytes, parameter numbers and character tables for key encoding, written from the xterm "Control Sequences"
/// document (PC-Style and VT220-Style Function Keys, Cursor keys, Keypad) and DEC VT220 documentation.
enum KeySequenceTable {
    // MARK: Modifier parameter (m = 1 + bits)

    /// The parameter value with no modifier bits; also the first parameter of `CSI 1 ; m X`.
    static let modifierBase = 1
    static let shiftBit = 1
    static let altBit = 2
    static let controlBit = 4

    // MARK: Cursor keys and Home/End

    /// Final byte of each cursor-style key: `CSI X` / `SS3 X` / `CSI 1 ; m X`.
    static let cursorFinals: [KeyCode: UInt8] = [
        .up: UInt8(ascii: "A"),
        .down: UInt8(ascii: "B"),
        .right: UInt8(ascii: "C"),
        .left: UInt8(ascii: "D"),
        .home: UInt8(ascii: "H"),
        .end: UInt8(ascii: "F"),
    ]

    // MARK: VT220 tilde keys

    /// Parameter of each editing key sent as `CSI n ~`.
    static let tildeNumbers: [KeyCode: Int] = [
        .insert: 2,
        .forwardDelete: 3,
        .pageUp: 5,
        .pageDown: 6,
    ]

    // MARK: Function keys

    /// F-key numbers that exist; anything else encodes to nothing.
    static let functionKeyRange: ClosedRange<Int> = 1 ... 20
    /// F1–F4 finals, sent as `SS3 X` or `CSI 1 ; m X`.
    static let ss3FunctionFinals: [Int: UInt8] = [
        1: UInt8(ascii: "P"),
        2: UInt8(ascii: "Q"),
        3: UInt8(ascii: "R"),
        4: UInt8(ascii: "S"),
    ]
    /// F5–F20 parameters for `CSI n ~` (VT220 numbering).
    static let functionTildeNumbers: [Int: Int] = [
        5: 15, 6: 17, 7: 18, 8: 19, 9: 20, 10: 21, 11: 23, 12: 24,
        13: 25, 14: 26, 15: 28, 16: 29, 17: 31, 18: 32, 19: 33, 20: 34,
    ]

    // MARK: Editing keys

    /// Shift+Tab: `CSI Z`.
    static let backTabFinal = UInt8(ascii: "Z")

    // MARK: Keypad

    /// The character each keypad key sends in numeric mode (DECKPNM). Enter is handled as CR.
    static let keypadCharacters: [KeypadKey: Character] = [
        .digit0: "0", .digit1: "1", .digit2: "2", .digit3: "3", .digit4: "4",
        .digit5: "5", .digit6: "6", .digit7: "7", .digit8: "8", .digit9: "9",
        .decimal: ".", .plus: "+", .minus: "-", .multiply: "*", .divide: "/", .equals: "=",
    ]
    /// The `SS3 x` final of each keypad key in application mode (DECKPAM).
    static let keypadApplicationFinals: [KeypadKey: UInt8] = [
        .digit0: UInt8(ascii: "p"), .digit1: UInt8(ascii: "q"), .digit2: UInt8(ascii: "r"),
        .digit3: UInt8(ascii: "s"), .digit4: UInt8(ascii: "t"), .digit5: UInt8(ascii: "u"),
        .digit6: UInt8(ascii: "v"), .digit7: UInt8(ascii: "w"), .digit8: UInt8(ascii: "x"),
        .digit9: UInt8(ascii: "y"), .decimal: UInt8(ascii: "n"), .enter: UInt8(ascii: "M"),
        .plus: UInt8(ascii: "k"), .minus: UInt8(ascii: "m"), .multiply: UInt8(ascii: "j"),
        .divide: UInt8(ascii: "o"), .equals: UInt8(ascii: "X"),
    ]

    // MARK: Control

    /// Control codes of the non-letter keys (VT220/xterm convention); letters use `InputByte.controlMask`.
    static let controlSymbols: [Character: UInt8] = [
        "@": 0x00, " ": 0x00, "2": 0x00,
        "[": 0x1B, "3": 0x1B,
        "\\": 0x1C, "4": 0x1C,
        "]": 0x1D, "5": 0x1D,
        "^": 0x1E, "6": 0x1E,
        "_": 0x1F, "/": 0x1F, "-": 0x1F, "7": 0x1F,
        "?": 0x7F, "8": 0x7F,
    ]
}
