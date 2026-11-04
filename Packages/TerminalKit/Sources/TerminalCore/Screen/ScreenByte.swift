import Foundation

/// Named C0 controls, CSI final bytes and mode numbers the screen model handles (ECMA-48, xterm `ctlseqs`).
enum ScreenByte {
    // MARK: C0 controls

    static let bel: UInt8 = 0x07
    static let bs: UInt8 = 0x08
    static let ht: UInt8 = 0x09
    static let lf: UInt8 = 0x0A
    static let vt: UInt8 = 0x0B
    static let ff: UInt8 = 0x0C
    static let cr: UInt8 = 0x0D

    // MARK: CSI markers and finals

    /// `?`: DEC private marker.
    static let decPrivateMarker = UInt8(ascii: "?")
    static let ich = UInt8(ascii: "@")
    static let cuu = UInt8(ascii: "A")
    static let cud = UInt8(ascii: "B")
    static let cuf = UInt8(ascii: "C")
    static let cub = UInt8(ascii: "D")
    static let cnl = UInt8(ascii: "E")
    static let cpl = UInt8(ascii: "F")
    static let cha = UInt8(ascii: "G")
    static let cup = UInt8(ascii: "H")
    static let ed = UInt8(ascii: "J")
    static let el = UInt8(ascii: "K")
    static let il = UInt8(ascii: "L")
    static let dl = UInt8(ascii: "M")
    static let dch = UInt8(ascii: "P")
    static let su = UInt8(ascii: "S")
    static let sd = UInt8(ascii: "T")
    static let ech = UInt8(ascii: "X")
    static let hpa = UInt8(ascii: "`")
    static let hpr = UInt8(ascii: "a")
    static let rep = UInt8(ascii: "b")
    static let vpa = UInt8(ascii: "d")
    static let vpr = UInt8(ascii: "e")
    static let hvp = UInt8(ascii: "f")
    static let setMode = UInt8(ascii: "h")
    static let resetMode = UInt8(ascii: "l")

    // MARK: Mode numbers

    /// IRM, ANSI mode 4.
    static let insertMode = 4
    /// LNM, ANSI mode 20.
    static let lineFeedNewLineMode = 20
    /// DECAWM, DEC private mode 7.
    static let autowrapMode = 7
    /// DECTCEM, DEC private mode 25.
    static let cursorVisibleMode = 25

    // MARK: Characters

    /// U+200D ZERO WIDTH JOINER: the next scalar joins the same cell.
    static let zeroWidthJoiner: Unicode.Scalar = "\u{200D}"
}
