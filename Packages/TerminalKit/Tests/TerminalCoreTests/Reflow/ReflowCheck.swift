@testable import TerminalCore
import Testing

/// Shared steps of the reflow tests (brief T13).
enum ReflowCheck {
    /// A `columns` × `rows` emulator fed `bytes`.
    static func emulator(columns: Int, rows: Int, _ bytes: [UInt8]) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: columns, rows: rows)
        emulator.feed(bytes)
        return emulator
    }

    /// Compares the snapshot with scrollback of `emulator` with the golden `name`.
    static func golden(
        _ emulator: TerminalEmulator,
        _ name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        ScreenGolden.check(
            TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true),
            name: name,
            sourceLocation: sourceLocation
        )
    }

    /// Expects `after` to show exactly what `before` showed: the same stream of lines (characters, widths, styles,
    /// links as values, soft-wrap and padding marks), the same cursor and pending wrap, and the same grid rows (style
    /// and link ids included).
    static func expectRestored(
        _ after: TerminalEmulator,
        _ before: TerminalEmulator,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(
            ReflowStream.lines(of: after.screen) == ReflowStream.lines(of: before.screen),
            sourceLocation: sourceLocation
        )
        #expect(after.screen.cursor == before.screen.cursor, sourceLocation: sourceLocation)
        #expect(after.screen.isWrapPending == before.screen.isWrapPending, sourceLocation: sourceLocation)
        #expect(after.screen.scrollbackCount == before.screen.scrollbackCount, sourceLocation: sourceLocation)
        #expect(after.screen.grid == before.screen.grid, sourceLocation: sourceLocation)
    }

    /// The characters of the cell under the cursor.
    static func characterAtCursor(_ emulator: TerminalEmulator) -> String {
        let cursor = emulator.screen.cursor
        var text = ""
        text.unicodeScalars.append(contentsOf: emulator.screen.characters(atRow: cursor.row, column: cursor.column))
        return text
    }
}
