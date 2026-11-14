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
    /// Applies `theme` to the session's view now (e.g. after the system appearance changed). Text already on
    /// screen is redrawn with the new colors.
    func apply(theme: TerminalTheme)
    /// Sets the session's font now (e.g. after the font changed in Settings). A font that is not installed falls back
    /// to the monospaced system font at `size`.
    func apply(fontName: String, size: Double)
    /// Sets the cursor's shape and blink now (e.g. after the cursor changed in Settings). A style the running program
    /// chose (DECSCUSR) stays until the program resets it; Reduce Motion stops the blink whatever is chosen.
    func apply(cursor: TerminalCursorSetting)
}
