import Foundation

/// One terminal: a shell process attached to the view that renders it.
@MainActor
public protocol TerminalSession: AnyObject {
    var id: UUID { get }
    /// The platform view that renders the session (an `NSView` on macOS). Opaque so CoreKit stays UI-free;
    /// the App casts it with `as? NSView`.
    var view: AnyObject { get }
    /// The current window title (OSC 0/2); initially the shell's name.
    var title: String { get }
    /// `nil` until the shell process has ended.
    var exitStatus: TerminalExitStatus? { get }
    /// Called once, on the main actor, when the process ends (including after `terminate()`).
    var onExit: (@MainActor (TerminalExitStatus) -> Void)? { get set }
    /// Called on the main actor when the program rang the bell (BEL, `0x07`, never the BEL that ends an OSC string).
    /// Sessions never play a sound. Several bells may fold into one call; the caller applies the rate limit.
    var onBell: (@MainActor () -> Void)? { get set }
    /// Called on the main actor when the user typed or pasted into the session, never for the terminal's own replies
    /// to a program.
    var onUserInput: (@MainActor () -> Void)? { get set }
    /// Called on the main actor with what the program reports about itself (step 50 A3): OSC 9;4 progress, OSC 9 and
    /// OSC 777 notifications (sanitized, capped, never logged), and `.output` once per chunk of output, after that
    /// chunk's other signals. The engine parses them with `TerminalAgentSignalParser`.
    var onAgentSignal: (@MainActor (TerminalAgentSignal) -> Void)? { get set }
    /// Whether the shell reports its prompts and commands (FR-TERM-19): `.off` without
    /// `TerminalConfiguration.shellIntegration`, `.unsupportedShell` for a shell other than zsh, `.waiting` until the
    /// first valid mark, `.active` after it.
    var shellIntegrationStatus: ShellIntegrationStatus { get }
    /// Called on the main actor each time `shellIntegrationStatus` changes.
    var onShellIntegrationStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)? { get set }
    /// Called once per finished command (and once, without exit status, for a command still running when the shell
    /// ended). Never called for a command without a nonce-signed `E` mark.
    var onShellCommand: (@MainActor (ShellCommand) -> Void)? { get set }
    /// Spawns the shell. Calling it again after the first successful call does nothing.
    func start() throws(TerminalError)
    /// Ends the shell. Does nothing before `start()` or after the process has ended.
    func terminate()
    /// What runs in the foreground of the session's pty: `.idle` for the idle shell, `.running` when another process
    /// group (e.g. `claude`, `npm run dev`) is in the foreground. Never blocks the main actor; `.idle` before
    /// `start()` and after the shell ended.
    func foregroundActivity() async -> TerminalForegroundActivity
    /// The shell's current folder, read from the process (libproc), so it works whether or not the shell reports
    /// it (OSC 7). Never blocks the main actor; `nil` before `start()`, after the shell ended or when unreadable.
    func shellWorkingDirectory() async -> URL?
    /// Whether the session's pty is at a secret prompt (FR-TERM-88): its termios has echo off in canonical mode, as
    /// ssh, sudo and `read -s` set it for a password. One non-blocking `tcgetattr` on the pty master; `false` before
    /// `start()`, after the shell ended or when unreadable.
    var isAtSecretPrompt: Bool { get }
    /// Applies `theme` to the session's view now (e.g. after the system appearance changed). Text already on
    /// screen is redrawn with the new colors.
    func apply(theme: TerminalTheme)
    /// Sets the session's font now (e.g. after the font changed in Settings). A font that is not installed falls back
    /// to the monospaced system font at `size`.
    func apply(fontName: String, size: Double)
    /// Sets the cursor's shape and blink now (e.g. after the cursor changed in Settings). A style the running program
    /// chose (DECSCUSR) stays until the program resets it; Reduce Motion stops the blink whatever is chosen.
    func apply(cursor: TerminalCursorSetting)
    /// Types `text` at the cursor as a paste (bracketed when the program enabled it; otherwise the session's existing
    /// multi-line paste question applies). Never adds a newline or presses Return.
    func insert(text: String)
    /// Presses `key` in the session as the user would type it (CHATSEND: the Chat composer's Return after its paste,
    /// its Stop's Escape): the key's bytes go to the program (`TerminalSessionKey.bytes`), `onUserInput` fires and a
    /// scrolled-up view returns to the live screen. Nothing before `start()` or after the shell ended.
    func press(_ key: TerminalSessionKey)
    /// Whether the running program turned bracketed paste on (mode 2004, as Claude Code does): `insert(text:)` then
    /// sends the text as one paste at once, without asking first (CHATSEND checks it before a paste it submits).
    var isBracketedPasteOn: Bool { get }
    /// Keeps `TerminalConfiguration.startupCommand` from being typed until `releaseStartupCommand(typing:)`: New AI
    /// Session opens its tab at once and checks its tool meanwhile. Does nothing once the command was typed or dropped.
    func holdStartupCommand()
    /// Puts `line` in place of the startup command that waits (New AI Session learns its options while the tab opens).
    /// Does nothing once the command was typed or dropped. The text is never logged.
    func replaceStartupCommand(with line: String)
    /// Ends `holdStartupCommand()`: `typing` types the command now if its first prompt has already come (else at its
    /// usual time); `false` forgets it, so nothing is typed.
    func releaseStartupCommand(typing: Bool)
    /// Types `line` and Return straight to the shell, as the startup command is typed: not a paste, and not the user
    /// typing (`onUserInput` does not fire). For the coordinator's tab once its `claude` has exited (step 52); the
    /// caller checks the shell is idle first (`foregroundActivity()`). Nothing before `start()` or after the shell
    /// ended. The text is never logged.
    func typeLine(_ line: String)

    // MARK: Command blocks (brief 49 Peer 4, FR-TERM-22/23/27)

    /// Whether the normal screen or its scrollback holds at least one prompt the shell marked (OSC 133 `A`).
    var hasPromptMarks: Bool { get }
    /// Scrolls the view so the previous or next marked prompt (from the view's top row) is its top row, clamped at the
    /// bottom of the scrollback. `false`, and nothing moves, when there is no such prompt or the clamp leaves the view
    /// where it is. Nothing is sent to the shell.
    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool
    /// The output of the last finished command: its rows from the `C` mark up to, not including, its `D` row (the next
    /// prompt's row), soft-wrapped rows joined, trailing blank lines dropped; `""` for a command that printed nothing.
    /// A command still running is not "last": the one before it is. `nil` without such a command (no marks, or its
    /// rows left the scrollback).
    func lastCommandOutput() -> String?
    /// Selects the rows of `lastCommandOutput()` and scrolls them into view; `false` when there is nothing to select.
    func selectLastCommandOutput() -> Bool
    /// Copy Clean (step 50 A11, FR-TERM-70): puts the selection's text on the pasteboard without box borders at the
    /// line edges, agent markers (`⏺ ⎿ ●`) with their indent, and trailing spaces. `false`, and the pasteboard is left
    /// alone, when nothing is selected. Plain Copy is unchanged.
    func copyCleanSelection() -> Bool
    /// Whether the view can move through a scrollback now (KX-03): `false` while the alternate screen is shown (a
    /// full-screen program; it has no scrollback). Re-read after each chunk of output (`onAgentSignal(.output)`).
    var canMoveViewport: Bool { get }
    /// Pages the view through the scrollback or returns it to the live screen (KX-03); `false`, and nothing moves, when
    /// it is already there or `canMoveViewport` is `false`. Output arriving later keeps a scrolled-up view where it is.
    /// Nothing is sent to the program.
    func moveViewport(_ move: TerminalScrollbackMove) -> Bool
    /// Clear Terminal (⌘K, FR-TERM-27): the scrollback and the screen are cleared, the current prompt line is kept at
    /// the top, and the marks above it are dropped. Nothing is sent to the shell.
    func clearScrollback()
    /// The normal buffer's scrollback and screen as plain text (FR-TERM-25): no escape sequences, soft-wrapped rows
    /// joined into logical lines, blank lines at the end dropped, the **last** lines kept within `maxLines` lines and
    /// `maxBytes` UTF-8 bytes. Never the alternate screen (a full-screen program's frames). Reads the buffer briefly on
    /// the main actor (or copies it under its lock) and builds the text off it.
    func scrollbackText(maxLines: Int, maxBytes: Int) async -> String

    // MARK: Agent turns (G7, FR-TERM-103/104)

    /// Whether the session's engine marks agent turns (each prompt submitted with ↩ to Claude Code or Codex on the
    /// normal screen). `false` on an engine whose rows carry no marks it can keep through reflow.
    var supportsAgentTurns: Bool { get }
    /// Whether the normal screen or its scrollback holds at least one agent turn.
    var hasAgentTurns: Bool { get }
    /// Scrolls the view so the previous or next agent turn is on screen (its row at the top unless the view is clamped
    /// at the live bottom) and briefly marks its row. `false`, and nothing moves, when there is no turn that way, on
    /// the alternate screen, or when `supportsAgentTurns` is `false`. Nothing is sent to the program, and the keyboard
    /// focus stays where it is.
    func jumpToAgentTurn(_ direction: TerminalPromptDirection) -> Bool
}
