import Foundation

/// Shell integration marks (TE-SEQ-38, brief 49 Peer 1).
///
/// - OSC 133 `A` / `C` / `D[;exit]` mark the cursor's row of the normal screen (`TerminalRow.shellMarks`); there is no
///   fresh line and no other effect. On the alternate screen, and for any other or malformed payload, ignored.
/// - OSC 633 payloads are queued whole for the host (`TerminalHostChanges.shellIntegrationPayloads`), which decodes
///   them with the session's nonce; the screen never reads them.
extension TerminalScreen {
    mutating func applySemanticPrompt(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        guard !isAlternateScreenActive, let mark = ShellIntegrationDecoder.semanticPromptMark(argument) else {
            return .ignored
        }
        switch mark {
        case .promptStart:
            grid[cursor.row].shellMarks.markPromptStart()
        case .commandStart:
            grid[cursor.row].shellMarks.markCommandStart()
        case let .commandFinished(exit):
            grid[cursor.row].shellMarks.markCommandFinished(exit: exit)
        case .commandLine:
            return .ignored // OSC 133 has no command line mark.
        }
        return .handled
    }

    mutating func queueShellIntegration(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        host.queueShellIntegration(Array(argument))
        return .handled
    }

    /// The prompts on the normal screen and its scrollback, oldest first (brief 49 Peer 1, for command blocks).
    /// Lines are absolute line numbers (`TerminalScreen+Scrollback`). A row may carry `D` and `A` together (the
    /// previous command finished, then the next prompt started): `D` belongs to the prompt before.
    public func shellPromptRecords() -> [TerminalPromptRecord] {
        var records: [TerminalPromptRecord] = []
        var current: TerminalPromptRecord?
        let normalGrid = isAlternateScreenActive ? inactiveGrid : grid
        let total = scrollback.count + normalGrid.count
        for index in 0 ..< total {
            let marks = index < scrollback.count ? scrollback.line(at: index).shellMarks
                : normalGrid[index - scrollback.count].shellMarks
            guard !marks.isEmpty else {
                continue
            }
            let line = firstLineNumber + index
            if marks.isCommandStart, current?.commandStartLine == nil {
                current?.commandStartLine = line
            }
            if marks.isCommandFinished, current?.commandFinishedLine == nil {
                current?.commandFinishedLine = line
                current?.exitStatus = marks.exitStatus
            }
            if marks.isPromptStart {
                if let finished = current {
                    records.append(finished)
                }
                current = TerminalPromptRecord(promptLine: line)
            }
        }
        if let last = current {
            records.append(last)
        }
        return records
    }
}
