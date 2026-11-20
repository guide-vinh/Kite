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
    /// SO (LS1): selects G1.
    static let so: UInt8 = 0x0E
    /// SI (LS0): selects G0.
    static let si: UInt8 = 0x0F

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
    static let cht = UInt8(ascii: "I")
    static let ech = UInt8(ascii: "X")
    static let cbt = UInt8(ascii: "Z")
    static let hpa = UInt8(ascii: "`")
    static let hpr = UInt8(ascii: "a")
    static let rep = UInt8(ascii: "b")
    static let vpa = UInt8(ascii: "d")
    static let vpr = UInt8(ascii: "e")
    static let hvp = UInt8(ascii: "f")
    static let tbc = UInt8(ascii: "g")
    static let setMode = UInt8(ascii: "h")
    static let resetMode = UInt8(ascii: "l")
    /// SGR, `CSI … m`.
    static let sgr = UInt8(ascii: "m")
    /// DECSTBM, `CSI t ; b r`.
    static let decstbm = UInt8(ascii: "r")
    /// SCOSC, `CSI s`.
    static let scosc = UInt8(ascii: "s")
    /// SCORC, `CSI u`.
    static let scorc = UInt8(ascii: "u")
    /// DECSTR is `CSI ! p`: intermediate `!`, final `p`.
    static let decstrIntermediate = UInt8(ascii: "!")
    static let decstrFinal = UInt8(ascii: "p")

    // MARK: T7 CSI markers, intermediates and finals

    /// `>`: secondary marker (DA2, XTVERSION, XTMODKEYS, kitty push).
    static let secondaryMarker = UInt8(ascii: ">")
    /// `=`: tertiary marker (DA3, kitty set).
    static let tertiaryMarker = UInt8(ascii: "=")
    /// `<`: kitty keyboard pop.
    static let lessThanMarker = UInt8(ascii: "<")
    /// DA1 / DA2 / DA3, `CSI … c`.
    static let deviceAttributes = UInt8(ascii: "c")
    /// DSR, `CSI … n`.
    static let dsr = UInt8(ascii: "n")
    /// XTWINOPS, `CSI … t`.
    static let windowOperations = UInt8(ascii: "t")
    /// Kitty keyboard protocol final, `CSI ? u` / `CSI > u` / `CSI < u` / `CSI = u`.
    static let kittyKeyboardFinal = UInt8(ascii: "u")
    /// DECSCUSR is `CSI Ps SP q`; XTVERSION is `CSI > q`.
    static let cursorStyleIntermediate = UInt8(ascii: " ")
    static let cursorStyleFinal = UInt8(ascii: "q")
    /// DECRQM is `CSI Pa $ p` / `CSI ? Pd $ p`.
    static let modeRequestIntermediate = UInt8(ascii: "$")
    static let modeRequestFinal = UInt8(ascii: "p")
    /// `CSI Ps % m`: vim's probe (see `TerminalScreen+CSIReports`).
    static let percentIntermediate = UInt8(ascii: "%")
    /// DSR 5: status report.
    static let dsrStatus = 5
    /// DSR 6: cursor position report.
    static let dsrCursorPosition = 6
    /// `CSI ? 996 n`: colour-scheme query (Contour's dark/light mode protocol).
    static let dsrColorScheme = 996
    /// XTWINOPS 22 / 23: push / pop the title (round B).
    static let titlePush = 22
    static let titlePop = 23

    // MARK: ESC finals and intermediates

    static let decsc = UInt8(ascii: "7")
    static let decrc = UInt8(ascii: "8")
    static let ind = UInt8(ascii: "D")
    static let nel = UInt8(ascii: "E")
    static let hts = UInt8(ascii: "H")
    static let ri = UInt8(ascii: "M")
    static let ris = UInt8(ascii: "c")
    /// DECKPAM `ESC =`: application keypad.
    static let deckpam = UInt8(ascii: "=")
    /// DECKPNM `ESC >`: numeric keypad.
    static let deckpnm = UInt8(ascii: ">")
    /// `ESC # 8` is DECALN.
    static let decalnIntermediate = UInt8(ascii: "#")
    static let decalnFinal = UInt8(ascii: "8")
    /// `ESC (` designates G0.
    static let designateG0 = UInt8(ascii: "(")
    /// `ESC )` designates G1.
    static let designateG1 = UInt8(ascii: ")")

    // MARK: Mode numbers

    /// IRM, ANSI mode 4.
    static let insertMode = 4
    /// LNM, ANSI mode 20.
    static let lineFeedNewLineMode = 20
    /// DECAWM, DEC private mode 7.
    static let autowrapMode = 7
    /// DECTCEM, DEC private mode 25.
    static let cursorVisibleMode = 25
    /// DECOM, DEC private mode 6.
    static let originMode = 6
    /// xterm: alternate screen, no clear (DEC private mode 47).
    static let alternateScreenMode = 47
    /// xterm: alternate screen, cleared when leaving it (1047).
    static let alternateScreenClearMode = 1047
    /// xterm: DECSC on set, DECRC on reset (1048).
    static let saveCursorMode = 1048
    /// xterm: DECSC + alternate screen cleared on set; normal screen + DECRC on reset (1049).
    static let alternateScreenSaveCursorMode = 1049

    // MARK: Selectors

    /// TBC 0: clear the tab stop at the cursor column.
    static let clearTabStopAtCursor = 0
    /// TBC 3: clear all tab stops.
    static let clearAllTabStops = 3

    // MARK: Characters

    /// U+200D ZERO WIDTH JOINER: the next scalar joins the same cell.
    static let zeroWidthJoiner: Unicode.Scalar = "\u{200D}"
}
