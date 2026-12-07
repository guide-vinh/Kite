import Foundation

/// Gives the `claude --settings` file of a session Kite starts, through which its status line also records the
/// account's usage (ADR 2026-12-07 claude-status-line-recorder). Implemented in ProcessKit.
public protocol ClaudeLaunchSettingsProviding: Sendable {
    /// - Parameters:
    ///   - folder: where `claude` starts (its project settings count).
    ///   - environment: the resolved login-shell environment.
    /// - Returns: `nil` whenever anything is in doubt: the session then starts exactly as without this.
    func settingsFile(folder: URL, in environment: ShellEnvironment) async -> URL?
}
