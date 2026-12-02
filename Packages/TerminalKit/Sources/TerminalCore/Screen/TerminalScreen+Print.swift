import Foundation

/// The print path: widths, combining marks and ZWJ clusters, VS16 emoji presentation (FR-TERM-50), skin tones and
/// flags (brief KE-C), wide characters, autowrap with the pending-wrap flag, insert mode (TE-SCR-02, -03, -04).
extension TerminalScreen {
    mutating func printRun(_ scalars: [Unicode.Scalar]) {
        // SO/SI and designations are not print actions, so the active set is fixed for the whole run.
        if charsets.isSpecialGraphicsActive {
            for scalar in scalars {
                printScalar(DECSpecialGraphics.map(scalar))
            }
        } else {
            // A `while` loop over the buffer: the array iterator is a generic call per scalar in debug builds.
            scalars.withUnsafeBufferPointer { buffer in
                var index = 0
                while index < buffer.count {
                    printScalar(buffer[index])
                    index += 1
                }
            }
        }
        lastActionWasPrint = true
    }

    mutating func printScalar(_ scalar: Unicode.Scalar) {
        if !joinsNextScalar, UnicodeWidth.isPrintableASCII(scalar.value) {
            // Fast path: printable ASCII is one column wide and never a joiner.
            printGraphic(scalar, width: UnicodeWidth.narrow)
            return
        }
        let isJoiner = scalar == ScreenByte.zeroWidthJoiner
        if joinsNextScalar {
            // The scalar after a ZWJ joins that cluster, whatever its width.
            joinsNextScalar = isJoiner
            joinPrevious(scalar)
            return
        }
        if scalar.value >= UnicodeWidth.emojiClusterFloor, let column = emojiClusterColumn(for: scalar) {
            grid[cursor.row].join(scalar, at: column)
            markDirty(cursor.row)
            // A skin tone after a one-cell base (`☝🏽`) makes it 2 cells, as VS16 does.
            widenForEmojiPresentation(at: column)
            return
        }
        let width = UnicodeWidth.width(of: scalar)
        if width == UnicodeWidth.zero, let column = joinColumn() {
            grid[cursor.row].join(scalar, at: column)
            markDirty(cursor.row)
            if scalar == UnicodeWidth.emojiPresentationSelector {
                widenForEmojiPresentation(at: column)
            }
        } else {
            // A width-0 scalar with no previous cell takes a cell of its own, one column wide (ADR 0031 D4).
            printGraphic(scalar, width: max(width, UnicodeWidth.narrow))
        }
        joinsNextScalar = isJoiner
    }

    /// Joins `scalar` to the previous cell, or prints it in a cell of its own when there is none.
    private mutating func joinPrevious(_ scalar: Unicode.Scalar) {
        if let column = joinColumn() {
            grid[cursor.row].join(scalar, at: column)
            markDirty(cursor.row)
        } else {
            printGraphic(scalar, width: UnicodeWidth.narrow)
        }
    }

    /// The cell `scalar` joins as part of an emoji cluster (brief KE-C; Ink's string-width counts each as 2 columns):
    /// a skin tone (`Emoji_Modifier`) after a character whose last scalar is an `Emoji_Modifier_Base` (`👍🏽`, also
    /// inside a ZWJ sequence); a regional indicator after a cell holding exactly one regional indicator, so a pair is
    /// one flag (`🇻🇳`) and a third starts a new cell. Only the last graphic character of this print sequence is
    /// joined; `nil` otherwise (the scalar prints in a cell of its own, 2 columns).
    private func emojiClusterColumn(for scalar: Unicode.Scalar) -> Int? {
        let isModifier = UnicodeWidth.isEmojiModifier(scalar)
        guard isModifier || UnicodeWidth.isRegionalIndicator(scalar), let column = lastGraphicColumn else {
            return nil
        }
        let characters = grid[cursor.row].characters(at: column)
        guard let last = characters.last else {
            return nil
        }
        if isModifier {
            return UnicodeWidth.isEmojiModifierBase(last) ? column : nil
        }
        return characters.count == 1 && UnicodeWidth.isRegionalIndicator(last) ? column : nil
    }

    /// VS16 or a skin tone after a text-default emoji (FR-TERM-50, brief KE-C): the base's cell at `column` becomes
    /// a wide pair, as Ink's string-width (and SwiftTerm, for VS16) count it, when the base was just printed and the
    /// next column is on the row (the cursor right after the base, no wrap pending; in insert mode the row shifts
    /// right by one). Otherwise (the base at the last column, the cursor moved, a base that is no emoji or already
    /// wide) the cell keeps its width. VS15 never changes a width.
    private mutating func widenForEmojiPresentation(at column: Int) {
        // No local copy of the row: it would make the edit below copy the cells.
        guard !isWrapPending, cursor.column == column + 1, column + 1 < columns,
              case .narrow = grid[cursor.row].cells[column].width,
              let base = grid[cursor.row].characters(at: column).first, UnicodeWidth.isNarrowEmoji(base)
        else {
            return
        }
        if modes.insert {
            grid[cursor.row].insertBlanks(at: column + 1, count: UnicodeWidth.narrow, blank: eraseCell())
            noteWork(columns - cursor.column)
        }
        grid[cursor.row].widen(at: column)
        noteCellWrites(UnicodeWidth.narrow)
        advance(by: UnicodeWidth.narrow)
    }

    /// The cell a width-0 scalar joins: the cell of the last graphic character of this print sequence; else the
    /// cell left of the cursor, or the cursor cell when a wrap is pending; a wide tail resolves to its head. `nil`
    /// at column 1 without a pending wrap.
    private func joinColumn() -> Int? {
        if let column = lastGraphicColumn {
            return column
        }
        var column = cursor.column
        if !isWrapPending {
            guard column > 0 else {
                return nil
            }
            column -= 1
        }
        if column > 0, grid[cursor.row].cells[column].width == .wideTail {
            column -= 1
        }
        return column
    }

    /// Prints a graphic character of width 1 or 2 at the cursor and advances it.
    mutating func printGraphic(_ scalar: Unicode.Scalar, width: Int) {
        lastPrintedScalar = scalar
        if width == UnicodeWidth.wide {
            printWide(scalar)
        } else {
            printNarrow(scalar)
        }
    }

    private mutating func printNarrow(_ scalar: Unicode.Scalar) {
        if isWrapPending {
            wrapToNextRow()
        }
        if agentTurnWindow != nil {
            noteAgentTurnPrint()
        }
        if modes.insert {
            let blank = eraseCell()
            grid[cursor.row].insertBlanks(at: cursor.column, count: UnicodeWidth.narrow, blank: blank)
            noteCellWrites(UnicodeWidth.narrow)
            noteWork(columns - cursor.column)
        }
        grid[cursor.row].writeNarrow(scalar, at: cursor.column, styleID: currentStyleID, linkID: currentLinkID)
        noteCellWrites(UnicodeWidth.narrow)
        markDirty(cursor.row)
        lastGraphicColumn = cursor.column
        advance(by: UnicodeWidth.narrow)
    }

    /// A wide character that does not fit (1-column screen, or the last column with DECAWM off) is dropped and the
    /// cursor stays; at the last column with DECAWM on it wraps first, leaving the last cell as it was. When that cell
    /// is a default blank it is marked as wrap padding (brief T13 item 6), so a later join drops it.
    private mutating func printWide(_ scalar: Unicode.Scalar) {
        guard columns >= UnicodeWidth.wide else {
            return
        }
        if isWrapPending {
            wrapToNextRow()
        }
        if cursor.column + UnicodeWidth.wide > columns {
            guard modes.autowrap else {
                return
            }
            wrapToNextRow(leavingPadding: grid[cursor.row].cells[cursor.column].isDefaultBlank)
        }
        if agentTurnWindow != nil {
            noteAgentTurnPrint()
        }
        if modes.insert {
            let blank = eraseCell()
            grid[cursor.row].insertBlanks(at: cursor.column, count: UnicodeWidth.wide, blank: blank)
            noteCellWrites(UnicodeWidth.wide)
            noteWork(columns - cursor.column)
        }
        grid[cursor.row].writeWide(scalar, at: cursor.column, styleID: currentStyleID, linkID: currentLinkID)
        noteCellWrites(UnicodeWidth.wide)
        markDirty(cursor.row)
        lastGraphicColumn = cursor.column
        advance(by: UnicodeWidth.wide)
    }

    /// Moves the cursor right past a character of `width`; at the end of the row it stays on the last column and,
    /// with DECAWM on, sets the pending-wrap flag.
    mutating func advance(by width: Int) {
        let next = cursor.column + width
        if next < columns {
            cursor.column = next
        } else {
            cursor.column = columns - 1
            isWrapPending = modes.autowrap
        }
    }

    /// Autowrap: marks the row soft-wrapped (with wrap padding when `leavingPadding`), then CR + index (scrolling at
    /// the bottom margin).
    mutating func wrapToNextRow(leavingPadding: Bool = false) {
        grid[cursor.row].isSoftWrapped = true
        grid[cursor.row].hasWrapPadding = leavingPadding
        markDirty(cursor.row)
        isWrapPending = false
        cursor.column = 0
        index()
    }
}
