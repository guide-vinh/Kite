import Foundation

/// Everything needed to start one terminal session.
public struct TerminalConfiguration: Sendable, Equatable {
    /// The directory the shell starts in (usually the project root).
    public let workingDirectory: URL
    /// The already-resolved login-shell environment (resolved once at app startup).
    public let shellEnvironment: ShellEnvironment
    /// Terminal font family name, from Settings in the App — never a literal in the kit.
    public let fontName: String
    /// Terminal font size in points, from Settings.
    public let fontSize: Double
    /// Variables that win over everything else in the child's environment.
    public let environmentOverrides: [String: String]
    /// Colors applied to the session's view when it is created; `nil` keeps the terminal library's defaults.
    public let theme: TerminalTheme?
    /// The project folder of the window the session belongs to; `nil` when there is none. Kite's own terminal opens
    /// ⌘-clicked `file://` links inside it in the editor; SwiftTerm ignores it.
    public let projectRoot: URL?
    /// The line typed at the shell's first prompt, as if the user typed it, followed by Return; `nil` types nothing.
    /// One line with no control characters (`AISessionCommand`); it is never put on the shell's command line.
    public let startupCommand: String?
    /// The cursor's shape and blink from Settings; a program's DECSCUSR overrides it until it resets.
    public let cursor: TerminalCursorSetting
    /// The installed shell integration (FR-TERM-19); `nil` (the default, or turned off in Settings) starts the shell
    /// without it.
    public let shellIntegration: ShellIntegrationSetup?
    /// Why a session has no shell integration although Settings has it on: this app run's install failed (S2). Only
    /// read when `shellIntegration` is `nil`.
    public let shellIntegrationFailure: ShellIntegrationError?
    /// The output a restored tab had (FR-TERM-25), shown read-only above the new shell's first prompt with a dim
    /// "Restored <saved date, time>" line; `nil` (the default) shows nothing. Plain text from a file: the session
    /// removes every control character but `\n` before showing it.
    public let restoredScrollback: TerminalSavedScrollback?

    public init(
        workingDirectory: URL,
        shellEnvironment: ShellEnvironment,
        fontName: String,
        fontSize: Double,
        environmentOverrides: [String: String] = [:],
        theme: TerminalTheme? = nil,
        projectRoot: URL? = nil,
        startupCommand: String? = nil,
        cursor: TerminalCursorSetting = .default,
        shellIntegration: ShellIntegrationSetup? = nil,
        shellIntegrationFailure: ShellIntegrationError? = nil,
        restoredScrollback: TerminalSavedScrollback? = nil
    ) {
        self.workingDirectory = workingDirectory
        self.shellEnvironment = shellEnvironment
        self.fontName = fontName
        self.fontSize = fontSize
        self.environmentOverrides = environmentOverrides
        self.theme = theme
        self.projectRoot = projectRoot
        self.startupCommand = startupCommand
        self.cursor = cursor
        self.shellIntegration = shellIntegration
        self.shellIntegrationFailure = shellIntegrationFailure
        self.restoredScrollback = restoredScrollback
    }
}
