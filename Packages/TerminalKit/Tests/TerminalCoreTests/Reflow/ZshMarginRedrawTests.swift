@testable import TerminalCore
import Testing

/// Brief G1-B1: zsh's line editor, when a typed word ends in the last column, prints the next character (an autowrap,
/// so a soft wrap), then `CR`, `EL 0` and the rest of the line on the continuation row. Recorded from zsh 5.9 on a
/// PTY: the row holding the prompt and `echo` filled to the margin, then `" \r\e[K \r \"ab\"\"cd\""`. The continuation
/// is the same command line: after a reflow it must read as one line, as it does on SwiftTerm.
struct ZshMarginRedrawTests {
    private typealias Input = ScreenInput

    /// An 8-column screen: `ab> echo` fills row 0, then zsh's redraw of the continuation row.
    private static let redraw: [UInt8] = Input.text("ab> echo") + Input.text(" ") + Input.text("\r")
        + Input.csi("K") + Input.text(" ") + Input.text("\r") + Input.text(" \"x\"")

    @Test func eraseFromColumnZeroOnTheContinuationRowKeepsTheCommandOneLine() {
        var emulator = ReflowCheck.emulator(columns: 8, rows: 3, Self.redraw)
        #expect(emulator.screen.row(at: 0).isSoftWrapped, "zsh's EL 0 from column 0 ended the command's wrap")
        emulator.resize(columns: 20, rows: 3)
        #expect(Self.text(ofRow: 0, in: emulator) == "ab> echo \"x\"")
    }

    private static func text(ofRow row: Int, in emulator: TerminalEmulator) -> String {
        var text = ""
        for column in 0 ..< emulator.screen.columns {
            text.unicodeScalars.append(contentsOf: emulator.screen.characters(atRow: row, column: column))
        }
        while text.last == " " {
            text.removeLast()
        }
        return text
    }
}
