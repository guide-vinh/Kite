import CoreKit
import Foundation
import SwiftTerm
import TerminalCore

/// Scrollback restore on SwiftTerm (brief 49 Peer 5, FR-TERM-25).
///
/// SwiftTerm's buffer is read on the main actor only, so the newest lines are read there, back from the end and no
/// further than the limits need (`TerminalPlainTextExport.tail`); the text is built from that copy off the main actor.
/// While a full-screen program shows the alternate buffer, SwiftTerm's only public reader of the normal buffer is
/// `getBufferAsData(kind: .normal)`: each row then counts as its own line (soft-wrapped rows are not joined).
public extension SwiftTermSession {
    func scrollbackText(maxLines: Int, maxBytes: Int) async -> String {
        let lines = newestNormalBufferLines(maxLines: maxLines, maxBytes: maxBytes)
        return await TerminalPlainTextBuilder.text(of: lines, maxLines: maxLines, maxBytes: maxBytes)
    }
}

extension SwiftTermSession {
    private static let emptyCell = Character("\u{0}")

    /// Feeds the restored output (`TerminalConfiguration.restoredScrollback`, sanitized, then the separator line)
    /// into the view before the shell starts. `feed(byteArray:)` is the emulator's input, not the process's output
    /// and not the user's keys, so `onOutput`, `onUserInput` and the startup command gate do not see it; the bytes
    /// hold no sequence that rings, titles or marks. Once; the bytes are dropped afterwards.
    ///
    /// SwiftTerm parses on the main actor and 256 KiB take longer than the 50 ms stall budget (fix round 2, N5): the
    /// bytes go in slices of whole lines (`SwiftTermRestoredFeed`), one per main-actor turn, the first one at once.
    /// The shell's output that arrives meanwhile is held by the view and fed after the last slice, so the prompt
    /// still comes below the separator.
    func feedRestoredScrollback() {
        guard !restoredScrollbackBytes.isEmpty else {
            return
        }
        guard let view = kiteView else {
            terminalView.feed(byteArray: restoredScrollbackBytes[...]) // Not Kite's view (never in the app): at once.
            restoredScrollbackBytes = []
            return
        }
        let slices = SwiftTermRestoredFeed.slices(of: restoredScrollbackBytes)
        restoredScrollbackBytes = []
        view.holdsOutput = true
        view.feed(byteArray: slices[0])
        let logger = logger
        Task { @MainActor [weak view] in
            for slice in slices.dropFirst() {
                await Task.yield() // One slice per turn: events and frames run in between.
                view?.feed(byteArray: slice)
            }
            view?.releaseHeldOutput()
            logger.debug("Restored a terminal tab's output")
        }
    }

    /// The newest physical lines of the normal buffer, oldest first, within what the limits need.
    func newestNormalBufferLines(maxLines: Int, maxBytes: Int) -> [TerminalPlainTextLine] {
        let terminal = terminalView.getTerminal()
        if terminal.isCurrentBufferAlternate {
            let rows = Self.normalBufferRows(of: terminal)
            return TerminalPlainTextExport.tail(count: rows.count, maxLines: maxLines, maxBytes: maxBytes) { index in
                TerminalPlainTextLine(text: rows[index], isSoftWrapped: false)
            }
        }
        return TerminalPlainTextExport.tail(
            count: SwiftTermPromptLog.lineCount(of: terminal), maxLines: maxLines, maxBytes: maxBytes
        ) { index in
            // SwiftTerm marks the continuation row (`isWrapped`), the export the row that continues.
            let continues = terminal.bufferLine(atRow: index + 1)?.isWrapped ?? false
            return Self.plainTextLine(terminal.bufferLine(atRow: index), continues: continues, terminal: terminal)
        }
    }

    /// One SwiftTerm row as plain text: wide characters once (the empty cell after them skipped), clusters whole,
    /// empty cells as blanks. `continues`: autowrap carried it on to the next row (that row's `isWrapped`).
    private static func plainTextLine(
        _ line: BufferLine?, continues: Bool, terminal: Terminal
    ) -> TerminalPlainTextLine {
        guard let line else {
            return TerminalPlainTextLine(text: "", isSoftWrapped: false)
        }
        let text = line.translateToString(
            trimRight: !continues,
            skipNullCellsFollowingWide: true,
            characterProvider: { cell in
                // An empty cell (code 0, not public in SwiftTerm) reads as U+0000: it is a blank on screen.
                let character = terminal.getCharacter(for: cell)
                return character == Self.emptyCell ? Character(TerminalCell.blankScalar) : character
            }
        )
        return TerminalPlainTextLine(text: text, isSoftWrapped: continues)
    }

    /// The normal buffer's rows while the alternate buffer is shown, from SwiftTerm's text export; the empty cell
    /// that follows a wide character comes out as U+0000 there and is removed.
    private static func normalBufferRows(of terminal: Terminal) -> [String] {
        let data = terminal.getBufferAsData(kind: .normal)
        let text = String(decoding: data, as: UTF8.self)
        return text.split(separator: "\n", omittingEmptySubsequences: false).map { row in
            String(String.UnicodeScalarView(row.unicodeScalars.filter { $0.value != 0 }))
        }
    }
}
