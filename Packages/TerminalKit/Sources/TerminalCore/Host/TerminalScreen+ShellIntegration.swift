import Foundation

/// Shell integration marks (TE-SEQ-38, brief 49 Peer 1; fix round 2 N1 and S1).
///
/// - OSC 133 `A` / `C` / `D[;exit]` mark the cursor's row of the normal screen (`TerminalRow.shellMarks`); there is no
///   fresh line and no other effect. On the alternate screen, and for any other or malformed payload, ignored.
/// - With a shell integration nonce (`TerminalEmulatorConfiguration.shellIntegrationNonce`) only `A` comes from
///   OSC 133: `C` and `D` mark the row only from OSC 633 marks signed with the nonce, so output that prints marks
///   (`cat` of a log, a remote shell) cannot start or finish a command or paint a failure mark.
/// - OSC 633 payloads are also queued whole for the host (`TerminalHostChanges.shellIntegrationPayloads`), which
///   decodes them with the same nonce.
extension TerminalScreen {
    mutating func applySemanticPrompt(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        guard !isAlternateScreenActive, let mark = ShellIntegrationDecoder.semanticPromptMark(argument) else {
            return .ignored
        }
        if mark != .promptStart, !host.configuration.shellIntegrationNonce.isEmpty {
            return .ignored // Signed OSC 633 marks set `C` and `D` instead.
        }
        markCursorRow(mark)
        return .handled
    }

    mutating func queueShellIntegration(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        host.queueShellIntegration(Array(argument))
        let nonce = host.configuration.shellIntegrationNonce
        guard !nonce.isEmpty, !isAlternateScreenActive else {
            return .handled
        }
        let decoder = ShellIntegrationDecoder(nonce: nonce)
        switch decoder.decode(number: ShellIntegrationDecoder.shellIntegrationNumber, payload: argument) {
        case .commandStart?:
            markCursorRow(.commandStart)
        case let .commandFinished(exit)?:
            markCursorRow(.commandFinished(exit: exit))
        default:
            break // `A` comes from OSC 133; `E` and anything unsigned mark no row.
        }
        return .handled
    }

    private mutating func markCursorRow(_ mark: ShellIntegrationMark) {
        switch mark {
        case .promptStart:
            grid[cursor.row].shellMarks.markPromptStart()
        case .commandStart:
            grid[cursor.row].shellMarks.markCommandStart()
        case let .commandFinished(exit):
            grid[cursor.row].shellMarks.markCommandFinished(exit: exit)
        case .commandLine:
            break // No row mark.
        }
    }

    /// The prompts on the normal screen and its scrollback, oldest first (brief 49 Peer 1, for command blocks).
    /// Lines are absolute line numbers (`TerminalScreen+Scrollback`); the rules are `TerminalPromptRecordFold`'s.
    public func shellPromptRecords() -> [TerminalPromptRecord] {
        shellPromptRecords(promptLines: firstLineNumber ..< Int.max)
    }

    /// The prompts whose prompt line is in `promptLines`, each with its command's marks even when those lie past
    /// the range. Reads the scrollback's mark index from the range's start (a binary search) and the rows of the
    /// normal screen; never walks the scrollback lines (fix round 2, S1).
    public func shellPromptRecords(promptLines: Range<Int>) -> [TerminalPromptRecord] {
        var fold = TerminalPromptRecordFold()
        let index = scrollbackMarks
        for entry in index.entries[index.firstIndex(atOrAfter: promptLines.lowerBound)...] {
            guard fold.add(entry.marks, at: entry.line, promptsBefore: promptLines.upperBound) else {
                return fold.finished()
            }
        }
        let normalGrid = isAlternateScreenActive ? inactiveGrid : grid
        let screenFirstLine = firstLineNumber + scrollback.count
        for row in max(promptLines.lowerBound - screenFirstLine, 0) ..< normalGrid.count {
            let marks = normalGrid[row].shellMarks
            guard marks.isEmpty || fold.add(marks, at: screenFirstLine + row, promptsBefore: promptLines.upperBound)
            else {
                break
            }
        }
        return fold.finished()
    }
}
