@testable import TerminalCore
import Testing

/// The scrollback memory bound with the default caps (brief T6 item 7, ADR 0031 D10, TE-SCR-09): many full,
/// densely styled 200-column lines pass through a default emulator; the count stops at the default line cap and
/// the byte estimate stays under `TerminalLimits.maxScrollbackBytes`. The run time shows in the test output.
struct ScrollbackMemoryTests {
    private typealias Input = ScreenInput

    enum Constants {
        static let columns = 200
        static let rows = 24
        static let pushedLines = 120_000
        static let firstLetter: UInt8 = 0x41
        static let letterCount = 26
    }

    /// A default 200 × 24 emulator whose bottom row is full and every cell differs in style from its neighbours
    /// (two truecolor styles alternating, one of them bold), written with real SGR input.
    private static func styledEmulator() -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: Constants.columns, rows: Constants.rows)
        var bytes = Input.csi("\(Constants.rows);1H")
        for column in 0 ..< Constants.columns {
            let style = column.isMultiple(of: 2) ? "38;2;255;0;128" : "1;48;2;1;2;3"
            let letter = Constants.firstLetter + UInt8(column % Constants.letterCount)
            bytes += Input.csi("0;" + style + "m") + [letter]
        }
        emulator.feed(bytes)
        return emulator
    }

    /// Each pushed line is the styled row put back into the bottom row, then a real LF through `apply`. This keeps
    /// the test about scrollback, not parser speed: feeding 120 000 × 200 SGR-styled cells through the parser would
    /// take minutes in a debug build.
    @Test func defaultCapsBoundManyStyledLines() {
        var screen = Self.styledEmulator().screen
        let bottom = Constants.rows - 1
        let row = screen.row(at: bottom)
        let styles = (0 ..< Constants.columns).map { screen.style(atRow: bottom, column: $0) }
        for _ in 0 ..< Constants.pushedLines {
            screen.grid[bottom] = row
            screen.apply(.execute(ScreenByte.lf))
        }
        #expect(screen.scrollbackCount == TerminalDefaults.scrollbackLines)
        #expect(screen.scrollback.byteCount <= TerminalLimits.maxScrollbackBytes)
        let oldest = screen.scrollbackLine(at: 0)
        #expect(oldest.columns == Constants.columns)
        #expect((0 ..< Constants.columns).allSatisfy { oldest.style(at: $0) == styles[$0] })
        #expect(styles[0] != styles[1])
    }
}
