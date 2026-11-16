/// The control sequences the agent fixtures are written with, by their ECMA-48 / DEC / xterm names (step 50 X1b).
///
/// Hand-written from public knowledge of how Ink (Node) and ratatui/crossterm (Rust) TUIs drive a terminal. Nothing
/// here was captured from a real tool. Pure: no CoreKit, no terminal engine.
enum AgentSequences {
    static let escape = "\u{1B}"
    static let csi = escape + "["
    static let osc = escape + "]"
    static let bell = "\u{07}"
    static let stringTerminator = escape + "\\"
    static let newline = "\r\n"

    // MARK: Modes

    /// DEC 2026 synchronized output (BSU / ESU as private mode set / reset).
    static let beginSynchronized = csi + "?2026h"
    static let endSynchronized = csi + "?2026l"
    static let hideCursor = csi + "?25l"
    static let showCursor = csi + "?25h"
    static let alternateScreenOn = csi + "?1049h"
    static let alternateScreenOff = csi + "?1049l"
    /// DEC 1007: the wheel sends cursor keys on the alternate screen.
    static let alternateScrollOn = csi + "?1007h"
    static let bracketedPasteOn = csi + "?2004h"

    // MARK: Cursor and erase

    static let eraseLine = csi + "2K"
    static let cursorToColumnOne = csi + "G"
    static let eraseScreen = csi + "2J"
    /// ED 3: erases the scrollback.
    static let eraseScrollback = csi + "3J"
    static let home = csi + "H"
    static let resetScrollRegion = csi + "r"
    /// RI: at the top margin it scrolls the region down.
    static let reverseIndex = escape + "M"

    static func up(_ count: Int) -> String {
        csi + "\(count)A"
    }

    /// CUP, 1-based like the sequence.
    static func position(row: Int, column: Int) -> String {
        csi + "\(row);\(column)H"
    }

    /// DECSTBM, 1-based and inclusive.
    static func scrollRegion(top: Int, bottom: Int) -> String {
        csi + "\(top);\(bottom)r"
    }

    /// Ink's `log-update` erase of the previous frame (`ansi-escapes` `eraseLines(count)`): erase the line, move up,
    /// `count` times (no move after the last), then back to column 1.
    static func eraseLines(_ count: Int) -> String {
        guard count > 0 else {
            return ""
        }
        var text = ""
        for index in 0 ..< count {
            text += eraseLine + (index < count - 1 ? up(1) : "")
        }
        return text + cursorToColumnOne
    }

    // MARK: SGR

    static let resetStyle = csi + "0m"
    static let bold = csi + "1m"
    static let dim = csi + "2m"
    static let italic = csi + "3m"
    static let strikethrough = csi + "9m"
    /// Curly underline, the colon form (`4:3`).
    static let curlyUnderline = csi + "4:3m"

    static func truecolor(red: Int, green: Int, blue: Int) -> String {
        csi + "38;2;\(red);\(green);\(blue)m"
    }

    static func indexedColor(_ index: Int) -> String {
        csi + "38;5;\(index)m"
    }

    // MARK: Queries

    /// The kitty keyboard protocol query; kitty-aware programs send it followed by DA1.
    static let kittyKeyboardQuery = csi + "?u"
    /// DA1, primary device attributes.
    static let deviceAttributes = csi + "c"
    /// DSR 6, cursor position report.
    static let cursorPositionQuery = csi + "6n"
    /// DECRQM for DEC 2026.
    static let synchronizedOutputQuery = csi + "?2026$p"
    /// OSC 10 (foreground) with ST, OSC 11 (background) with BEL: both terminators appear in the wild.
    static let foregroundQuery = osc + "10;?" + stringTerminator
    static let backgroundQuery = osc + "11;?" + bell
}
