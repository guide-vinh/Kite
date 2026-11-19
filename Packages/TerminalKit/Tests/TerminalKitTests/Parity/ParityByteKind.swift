/// What the bytes of the engine parity stream are (brief KE-B: document the mix, bytes per kind).
enum ParityByteKind: String, CaseIterable, Sendable {
    /// Printable ASCII.
    case asciiText = "ascii-text"
    /// Printable non-ASCII: box drawing, `⏺ ⎿ ✻` and the spinner, Vietnamese (NFC and NFD), CJK.
    case otherText = "non-ascii-text"
    /// CR and LF.
    case lineBreak = "cr-lf"
    /// SGR (`CSI … m`).
    case sgr
    /// Cursor moves and erases: CUP, CUU, CHA, EL.
    case cursorErase = "cursor-erase"
    /// DECSTBM set and reset.
    case scrollRegion = "decstbm"
    /// DEC private modes: 2026, 1049, 25, 1000 / 1002 / 1003 / 1006.
    case decMode = "dec-mode"
    /// OSC 8 hyperlink open and close.
    case hyperlink = "osc8"
}
