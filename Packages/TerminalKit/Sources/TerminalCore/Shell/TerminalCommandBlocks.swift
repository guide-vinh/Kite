import Foundation

/// Command blocks over the prompts the shell marked (brief 49 Peer 4, FR-TERM-22/23/24/27), shared by both engines.
/// Pure. Every line of one call is in the same numbering as the records (absolute lines on Kite's engine,
/// scroll-invariant lines on SwiftTerm).
public enum TerminalCommandBlocks {
    /// The prompt a jump from `topLine` (the view's top row) lands on: the last prompt above it when `older`, else the
    /// first one below it; `nil` when there is none.
    public static func jumpTarget(from topLine: Int, older: Bool, in records: [TerminalPromptRecord]) -> Int? {
        let lines = records.map(\.promptLine)
        return older ? lines.last { $0 < topLine } : lines.first { $0 > topLine }
    }

    /// The rows of the last finished command's output: from its `C` row up to, not including, its `D` row (where the
    /// next prompt starts). A command still running (no `D` yet), or a prompt where nothing ran, is skipped: the
    /// command before it is "last". `nil` without a finished command, or when the last finished command's `C` row is
    /// gone (its start left the scrollback).
    public static func lastOutputLines(in records: [TerminalPromptRecord]) -> Range<Int>? {
        for record in records.reversed() {
            guard let finished = record.commandFinishedLine else {
                continue
            }
            guard let start = record.commandStartLine else {
                return nil
            }
            return start ..< max(start, finished)
        }
        return nil
    }

    /// The prompts whose command finished with a non-zero exit status (130 for ⌃C included), oldest first.
    public static func failedPrompts(in records: [TerminalPromptRecord]) -> [TerminalFailedPrompt] {
        records.compactMap { record in
            guard let status = record.exitStatus, status != 0 else {
                return nil
            }
            return TerminalFailedPrompt(line: record.promptLine, exitStatus: status)
        }
    }

    /// The first line Clear Terminal keeps: the last prompt's line when that prompt is idle (its command has not
    /// started), on the screen and not below the cursor, so a prompt of several rows stays whole; otherwise the
    /// cursor's line.
    public static func clearKeptLine(
        cursorLine: Int,
        screenFirstLine: Int,
        records: [TerminalPromptRecord]
    ) -> Int {
        guard let last = records.last, last.commandStartLine == nil,
              last.promptLine >= screenFirstLine, last.promptLine <= cursorLine
        else {
            return cursorLine
        }
        return last.promptLine
    }

    // MARK: Text of Kite's own buffer

    /// A stream selection over `lines` in `reader`, from the first line's start to the end of the last line that
    /// holds text (trailing blank lines are left out); `nil` when no line of `lines` holds text or `lines` starts
    /// outside `reader`.
    public static func outputSelection(_ lines: Range<Int>, in reader: TerminalBufferReader) -> TerminalSelection? {
        guard reader.lineRange.contains(lines.lowerBound) else {
            return nil
        }
        let available = lines.clamped(to: reader.lineRange)
        guard let last = available.reversed().first(where: { hasText(reader.line($0)) }) else {
            return nil
        }
        let start = TerminalTextPosition(line: available.lowerBound, column: 0)
        var selection = TerminalSelection.begin(at: start, granularity: .character, in: reader)
        selection.extend(to: TerminalTextPosition(line: last, column: reader.columns), in: reader)
        return selection
    }

    /// The text of `lines` in `reader` as Copy gives it (soft-wrapped rows joined, trailing blanks of each line and
    /// trailing blank lines dropped); `""` when the lines hold no text; `nil` when `lines` starts outside `reader`.
    public static func outputText(_ lines: Range<Int>, in reader: TerminalBufferReader) -> String? {
        guard reader.lineRange.contains(lines.lowerBound) else {
            return nil
        }
        guard let selection = outputSelection(lines, in: reader) else {
            return ""
        }
        return TerminalSelectionText.text(of: selection, in: reader)
    }

    /// True when some cell of `line` holds a character other than a blank.
    static func hasText(_ line: TerminalBufferLine?) -> Bool {
        guard let line else {
            return false
        }
        return (0 ..< line.textEnd).contains { column in
            line.characters(at: column).contains { $0 != TerminalCell.blankScalar }
        }
    }
}
