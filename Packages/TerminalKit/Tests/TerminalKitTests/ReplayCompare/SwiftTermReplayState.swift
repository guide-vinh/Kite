import SwiftTerm

/// Reads a `ReplayScreenState` from SwiftTerm's headless `Terminal` through its public API only (brief T16 B2).
///
/// Normalisation: a NUL cell reads as a space; the cell after a wide character (width 0, code 0) is skipped in the
/// text, like TerminalCore's wide tail; a cursor column equal to the width (SwiftTerm's pending wrap) reads as the
/// last column, where TerminalCore keeps the cursor with its own pending-wrap flag.
enum SwiftTermReplayState {
    private static let nul: Character = "\u{0}"

    static func state(of terminal: SwiftTerm.Terminal, delegate: ReplaySwiftTermDelegate) -> ReplayScreenState {
        var state = ReplayScreenState()
        state.isAlternateScreen = terminal.isCurrentBufferAlternate
        for index in 0 ..< terminal.rows {
            guard let line = terminal.getLine(row: index) else {
                continue
            }
            let cells = (0 ..< min(terminal.cols, line.count)).map { line[$0] }
            state.rows.append(text(of: cells, terminal: terminal))
            state.styles.append(cells.map { style($0.attribute) })
        }
        let cursor = terminal.getCursorLocation()
        state.cursorRow = cursor.y
        state.cursorColumn = min(cursor.x, max(0, terminal.cols - 1))
        state.cursorVisible = delegate.cursorVisible
        state.modes = modes(of: terminal)
        return state
    }

    private static func text(of cells: [CharData], terminal: SwiftTerm.Terminal) -> String {
        var text = ""
        for (column, cell) in cells.enumerated() {
            if column > 0, cell.width == 0, cells[column - 1].width == 2 {
                continue
            }
            let character = terminal.getCharacter(for: cell)
            text.append(character == nul ? " " : character)
        }
        return ReplayText.trimmingTrailingSpaces(text)
    }

    private static func style(_ attribute: Attribute) -> ReplayCellStyle {
        let style = attribute.style
        return ReplayCellStyle(
            bold: style.contains(.bold),
            dim: style.contains(.dim),
            italic: style.contains(.italic),
            underline: style.contains(.underline) || attribute.underlineStyle != .none,
            inverse: style.contains(.inverse),
            strikethrough: style.contains(.crossedOut),
            foreground: color(attribute.fg),
            background: color(attribute.bg)
        )
    }

    private static func color(_ color: Attribute.Color) -> ReplayColor {
        switch color {
        case let .ansi256(code): .indexed(code)
        case let .trueColor(red, green, blue): .rgb(red: red, green: green, blue: blue)
        case .defaultColor, .defaultInvertedColor: .default
        }
    }

    private static func modes(of terminal: SwiftTerm.Terminal) -> [Int: Bool] {
        [
            ReplayModes.applicationCursorKeys: terminal.applicationCursor,
            ReplayModes.mouseNormal: terminal.mouseMode == .vt200,
            ReplayModes.mouseButtonEvent: terminal.mouseMode == .buttonEventTracking,
            ReplayModes.mouseAnyEvent: terminal.mouseMode == .anyEvent,
            ReplayModes.bracketedPaste: terminal.bracketedPasteMode,
            ReplayModes.synchronizedOutput: terminal.synchronizedOutputActive,
        ]
    }
}
