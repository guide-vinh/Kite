import TerminalCore

/// Reads a `ReplayScreenState` from TerminalCore's emulator (brief T16 B2).
enum KiteReplayState {
    static func state(of emulator: TerminalEmulator) -> ReplayScreenState {
        let screen = emulator.screen
        var state = ReplayScreenState()
        state.isAlternateScreen = screen.isAlternateScreenActive
        for index in 0 ..< screen.rows {
            let row = screen.row(at: index)
            state.rows.append(text(of: row))
            state.styles.append(row.cells.map { style(emulator.style(of: $0)) })
        }
        state.cursorRow = screen.cursor.row
        state.cursorColumn = screen.cursor.column
        state.cursorVisible = screen.modes.cursorVisible
        state.modes = modes(screen.modes)
        return state
    }

    /// The row's characters (a wide character once, its tail skipped), trailing spaces removed.
    private static func text(of row: TerminalRow) -> String {
        var scalars = String.UnicodeScalarView()
        for cell in row.cells where cell.width != .wideTail {
            scalars.append(contentsOf: row.characters(of: cell))
        }
        return ReplayText.trimmingTrailingSpaces(String(scalars))
    }

    private static func style(_ style: TerminalStyle) -> ReplayCellStyle {
        let attributes = style.attributes
        return ReplayCellStyle(
            bold: attributes.contains(.bold),
            dim: attributes.contains(.dim),
            italic: attributes.contains(.italic),
            underline: style.underline != .none,
            inverse: attributes.contains(.inverse),
            strikethrough: attributes.contains(.strikethrough),
            foreground: color(style.foreground),
            background: color(style.background)
        )
    }

    private static func color(_ color: TerminalColor) -> ReplayColor {
        switch color {
        case .default: .default
        case let .indexed(index): .indexed(index)
        case let .rgb(red, green, blue): .rgb(red: red, green: green, blue: blue)
        }
    }

    private static func modes(_ modes: TerminalModes) -> [Int: Bool] {
        [
            ReplayModes.applicationCursorKeys: modes.applicationCursorKeys,
            ReplayModes.mouseNormal: modes.mouseTracking == .normal,
            ReplayModes.mouseButtonEvent: modes.mouseTracking == .buttonEvent,
            ReplayModes.mouseAnyEvent: modes.mouseTracking == .anyEvent,
            ReplayModes.bracketedPaste: modes.bracketedPaste,
            ReplayModes.synchronizedOutput: modes.synchronizedOutput,
        ]
    }
}
