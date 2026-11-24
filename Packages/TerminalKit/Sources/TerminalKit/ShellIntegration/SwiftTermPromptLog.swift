import SwiftTerm
import TerminalCore

/// The prompts of a SwiftTerm session by `BufferLine` identity (brief 49 Peer 1): for each OSC 633 `A`, the prompt's
/// line, then the lines where its command's output started (`C`) and where it finished (`D`), with the exit status
/// SwiftTerm's own OSC 133 parser does not keep. Lines are held weakly, so a line trimmed from the scrollback drops
/// out; SwiftTerm keeps the lines (and its own prompt marks) through reflow.
///
/// SwiftTerm v1.19.0 makes `yBase` and the line count internal: the cursor's line is found from the public
/// `bufferLine(atRow:)` (line count by bisection) and `getCursorLocation()`, with `lines = yBase + rows`.
@MainActor
final class SwiftTermPromptLog {
    private final class Entry {
        weak var prompt: BufferLine?
        weak var commandStart: BufferLine?
        weak var commandFinished: BufferLine?
        var exitStatus: Int32?

        init(prompt: BufferLine) {
            self.prompt = prompt
        }
    }

    private var entries: [Entry] = []

    /// Notes `mark` at the cursor's line of `terminal`'s normal buffer. A `D` belongs to the newest prompt (the next
    /// prompt's `A` follows it), once that prompt's command started.
    func record(_ mark: ShellIntegrationMark, in terminal: Terminal) {
        guard !terminal.isCurrentBufferAlternate, let line = Self.cursorLine(of: terminal) else {
            return
        }
        switch mark {
        case .promptStart:
            entries.removeAll { $0.prompt == nil || $0.prompt === line }
            entries.append(Entry(prompt: line))
            if entries.count > TerminalKitLimits.maxTrackedPrompts {
                entries.removeFirst(entries.count - TerminalKitLimits.maxTrackedPrompts)
            }
        case .commandStart:
            if let last = entries.last, last.commandStart == nil {
                last.commandStart = line
            }
        case let .commandFinished(exit):
            // Only after this prompt's own `C` (brief 49 fix round 2, N1); the decoder passes only signed marks.
            if let last = entries.last, last.commandStart != nil, last.commandFinished == nil {
                last.commandFinished = line
                last.exitStatus = exit
            }
        case .commandLine:
            break
        }
    }

    /// Whether the newest prompt with a finished command still has its lines and its output spans at least one line
    /// (what `TerminalCommandBlocks.lastOutputLines` needs). O(prompts), no buffer walk: the context menu asks on every
    /// validation (brief 49 fix round 2, N9).
    var hasFinishedCommand: Bool {
        guard let last = entries.last(where: { $0.commandFinished != nil }) else {
            return false
        }
        return last.prompt != nil && last.commandStart != nil && last.commandStart !== last.commandFinished
    }

    /// The prompts still in `terminal`'s normal buffer whose line still carries SwiftTerm's prompt mark (a recycled
    /// line lost it), oldest first, in scroll-invariant line numbers (row + lines trimmed so far). Empty while the
    /// alternate buffer is shown.
    func records(in terminal: Terminal) -> [TerminalPromptRecord] {
        guard !terminal.isCurrentBufferAlternate else {
            return []
        }
        var rows: [ObjectIdentifier: Int] = [:]
        for row in 0 ..< Self.lineCount(of: terminal) {
            if let line = terminal.bufferLine(atRow: row) {
                rows[ObjectIdentifier(line)] = row
            }
        }
        let base = terminal.buffer.totalLinesTrimmed
        let row = { (line: BufferLine?) in line.flatMap { rows[ObjectIdentifier($0)] } }
        return entries.compactMap { entry in
            guard let promptRow = row(entry.prompt), !terminal.semanticPromptMarks(at: promptRow).isEmpty else {
                return nil
            }
            let finishedRow = row(entry.commandFinished)
            return TerminalPromptRecord(
                promptLine: base + promptRow,
                commandStartLine: row(entry.commandStart).map { base + $0 },
                commandFinishedLine: finishedRow.map { base + $0 },
                exitStatus: finishedRow == nil ? nil : entry.exitStatus
            )
        }
    }

    /// The line the cursor is on.
    static func cursorLine(of terminal: Terminal) -> BufferLine? {
        let row = lineCount(of: terminal) - terminal.rows + terminal.getCursorLocation().y
        return terminal.bufferLine(atRow: row)
    }

    /// How many lines the current buffer holds: the first row `bufferLine(atRow:)` has no line for.
    static func lineCount(of terminal: Terminal) -> Int {
        var high = max(terminal.rows, 1)
        while terminal.bufferLine(atRow: high - 1) != nil {
            high *= 2
        }
        var low = 0 // Rows below `low` all have a line; `high - 1` has none.
        while low < high {
            let middle = (low + high) / 2
            if terminal.bufferLine(atRow: middle) != nil {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
