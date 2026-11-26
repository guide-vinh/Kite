import Foundation

/// Whether a key the user pressed starts an agent turn (G7, FR-TERM-105), and where the turn's mark goes. Pure.
///
/// A turn is taken only when all of these hold:
/// - the key sent exactly a submit: CR (`↩`, keypad Enter, ⌥↩ without Meta), or CR LF in line-feed/new-line mode.
///   ⇧↩ (ESC CR), ⌥↩ as Meta (ESC CR) and ⌃J (LF) insert a new line in a multi-line prompt and are no turn;
///   a paste never is one either (it does not pass through here);
/// - the normal screen is shown: a full-screen program's alternate screen has no scrollback to jump through;
/// - a program other than the shell has the terminal's foreground at the moment of the key: an ↩ at the shell's own
///   prompt is a command (its block mark is the shell integration's), even when it starts an agent;
/// - that program is Claude Code or Codex (`TerminalForegroundActivity.runsAIAgent`, checked right after the key;
///   `keepsTurn`).
///
/// The mark goes on the topmost row the program prints on while the turn's window is open (`movesCandidate`): an
/// Ink-style agent (Claude Code) reprints its live area from its top, where the submitted prompt is written into the
/// transcript; a ratatui-style agent (Codex) writes history lines above its viewport. The cursor's row is neither:
/// it sits in the agent's input box.
public enum TerminalAgentTurnRule {
    /// Who had the terminal's foreground when the key was pressed.
    public enum Foreground: Sendable, Equatable {
        /// The shell itself (its prompt or line editor).
        case shell
        /// Another process group (an agent, an editor, any program).
        case program
        /// Not readable (no PTY, the session ended).
        case unknown
    }

    private static let carriageReturn: UInt8 = 0x0D
    private static let lineFeed: UInt8 = 0x0A

    /// True when `bytes`, the encoding of one key, submit the line: CR, or CR LF (LNM).
    public static func isSubmit(_ bytes: [UInt8]) -> Bool {
        bytes == [carriageReturn] || bytes == [carriageReturn, lineFeed]
    }

    /// True when a key that sent `bytes` arms a turn: a submit on the normal screen while a program other than the
    /// shell has the foreground. The agent check follows (`keepsTurn`).
    public static func armsTurn(bytes: [UInt8], isAlternateScreen: Bool, foreground: Foreground) -> Bool {
        isSubmit(bytes) && !isAlternateScreen && foreground == .program
    }

    /// True when the armed turn stays: the foreground program is Claude Code or Codex.
    public static func keepsTurn(runsAIAgent: Bool) -> Bool {
        runsAIAgent
    }

    /// True when a print on screen row `printedRow` takes the candidate mark from `candidateRow`: there is no
    /// candidate yet, or the print is above it. `candidateRow` is `nil` before the first print; a candidate that
    /// left the screen (into the scrollback) is final and the caller does not ask.
    public static func movesCandidate(printedRow: Int, candidateRow: Int?) -> Bool {
        guard let candidateRow else {
            return true
        }
        return printedRow < candidateRow
    }
}
