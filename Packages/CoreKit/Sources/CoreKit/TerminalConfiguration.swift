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

    public init(
        workingDirectory: URL,
        shellEnvironment: ShellEnvironment,
        fontName: String,
        fontSize: Double,
        environmentOverrides: [String: String] = [:],
        theme: TerminalTheme? = nil
    ) {
        self.workingDirectory = workingDirectory
        self.shellEnvironment = shellEnvironment
        self.fontName = fontName
        self.fontSize = fontSize
        self.environmentOverrides = environmentOverrides
        self.theme = theme
    }
}
