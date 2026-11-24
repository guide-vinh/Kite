import CoreKit
import Foundation
import TerminalKit

/// What the app embedding a `TerminalSurface` decides: the shell's environment, the appearance, where ⌘-clicked files
/// open, the secure input policy and the shell integration. The surface holds its host strongly.
@MainActor
public protocol TerminalEmbedHost: AnyObject {
    /// The environment the shell runs with (a login shell's, ideally); `nil` when it cannot be had (the waiting task
    /// was cancelled): `TerminalSurface.start()` then starts nothing. It must return promptly once the calling task is
    /// cancelled (`TerminalSurface.terminate()` cancels a start still waiting); a wait that ignores cancellation keeps
    /// that task alive until the environment arrives.
    func shellEnvironment() async -> ShellEnvironment?
    /// The appearance a new session starts with; read at each start. Push later changes with `apply(_:)`.
    var appearance: TerminalAppearance { get }
    /// Opens a ⌘-clicked file inside `TerminalEmbedConfiguration.projectRoot`; `false`: the package default (the file
    /// is revealed in Finder). Used by the package default provider only.
    func open(_ link: TerminalEditorLink) -> Bool
    /// Whether secure input turns on at a password prompt.
    var securesPasswordPrompts: Bool { get }
    /// The shell integration of a new session, read once at each start: the installed setup, the install's error, or
    /// `nil` for a plain shell.
    var shellIntegration: Result<ShellIntegrationSetup, ShellIntegrationError>? { get }
    /// The configuration of one new session. The default builds it from `appearance`, `shellIntegration` and the
    /// surface's configuration; a host with its own configuration rules implements it.
    func sessionConfiguration(
        environment: ShellEnvironment, embed: TerminalEmbedConfiguration, launch: TerminalSurfaceLaunch
    ) -> TerminalConfiguration
}

/// The default session configuration of a host.
public extension TerminalEmbedHost {
    /// The configuration from `appearance`, `shellIntegration` (an install error is passed on to the session) and
    /// `embed`'s working directory and project root, with `launch`'s startup command and restored output.
    func sessionConfiguration(
        environment: ShellEnvironment, embed: TerminalEmbedConfiguration, launch: TerminalSurfaceLaunch
    ) -> TerminalConfiguration {
        let appearance = appearance
        let integration = shellIntegration
        var setup: ShellIntegrationSetup?
        var failure: ShellIntegrationError?
        switch integration {
        case let .success(installed): setup = installed
        case let .failure(error): failure = error
        case nil: break
        }
        return TerminalConfiguration(
            workingDirectory: embed.workingDirectory,
            shellEnvironment: environment,
            fontName: appearance.fontName,
            fontSize: appearance.fontSize,
            theme: appearance.theme,
            projectRoot: embed.projectRoot,
            startupCommand: launch.startupCommand,
            cursor: appearance.cursor,
            shellIntegration: setup,
            shellIntegrationFailure: failure,
            restoredScrollback: launch.restoredScrollback
        )
    }
}
