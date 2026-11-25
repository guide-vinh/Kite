import Foundation

/// `TerminalImagePathDetector` over plain text (G11): the scrollback text both engines give (`scrollbackText`, soft
/// wraps already joined), for Open Last Image and for stepping through the images a tab printed.
public extension TerminalImagePathDetector {
    /// The image paths in `text`, one logical line per line break (`\n`, `\r\n`, `\r`), in the order they were
    /// printed. Each character is one cell; the cell ranges count characters, not terminal columns.
    static func paths(inText text: String) -> [TerminalImagePath] {
        var found: [TerminalImagePath] = []
        var number = 0
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            defer { number += 1 }
            guard line.contains(".") else {
                continue
            }
            var cells: [TerminalTextCell] = []
            var column = 0
            for character in line {
                cells.append(TerminalTextCell(
                    line: number, column: column, end: column + 1, scalars: Array(character.unicodeScalars)
                ))
                column += 1
            }
            found += paths(in: cells)
        }
        return found
    }
}
