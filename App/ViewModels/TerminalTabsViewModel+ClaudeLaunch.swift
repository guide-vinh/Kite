import CoreKit
import Foundation

/// Kite's own Claude Code lines (New AI Session, the coordinator, Resume) start with the status line recorder when
/// `AISessionServices.claudeLaunch` gives a settings file. The Custom command and a `claude` typed by the user never
/// do.
extension TerminalTabsViewModel {
    /// `command` with `--settings <file>`; `command` itself for another tool, or when there is no file.
    func recordingUsage(_ command: AISessionCommand, folder: URL, environment: ShellEnvironment) async
        -> AISessionCommand
    {
        guard command.toolNameToCheck == AgentToolKind.claude.command, let launch = aiSession.claudeLaunch,
              let file = await launch.settingsFile(folder: folder, in: environment)
        else {
            return command
        }
        let line = ClaudeLaunchLine.adding(settingsFile: file, to: command.line)
        // `try?`: a line that cannot be typed (no path makes one) leaves the plain line.
        return (try? AISessionCommand(settingsValue: line)) ?? command
    }
}
