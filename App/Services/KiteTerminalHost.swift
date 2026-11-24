import CoreKit
import Foundation
import Observation
import TerminalKit
import TerminalUI

/// Kite as the host of its terminal surfaces (TEMB step 3), one per terminal panel: the login-shell environment from
/// `ShellEnvironmentLoader`, the appearance settings and the panel's current theme (`TerminalAppearanceSync`), the
/// Settings' secure input policy and shell integration. Each session's configuration comes from
/// `TerminalConfigurationFactory`, as before the surfaces existed.
///
/// ⌘-clicked project files keep going to `TerminalEditorLinkRouter` through the session providers the composition
/// root builds (`AppEnvironment.terminalSessionProvider`); `open(_:)` is only asked by the package default provider,
/// which Kite does not use, so it declines.
@MainActor
final class KiteTerminalHost: TerminalEmbedHost {
    private let loader: ShellEnvironmentLoader
    private let appearanceSettings: AppearanceSettingsViewModel
    private let appearanceSync: TerminalAppearanceSync
    private let configurationFactory: TerminalConfigurationFactory
    private let settings: any SettingsStore

    init(
        loader: ShellEnvironmentLoader,
        appearanceSettings: AppearanceSettingsViewModel,
        appearanceSync: TerminalAppearanceSync,
        configurationFactory: TerminalConfigurationFactory,
        settings: any SettingsStore
    ) {
        self.loader = loader
        self.appearanceSettings = appearanceSettings
        self.appearanceSync = appearanceSync
        self.configurationFactory = configurationFactory
        self.settings = settings
    }

    /// The resolved environment, or `nil` while it is still loading.
    var readyEnvironment: ShellEnvironment? {
        guard case let .ready(environment) = loader.state else {
            return nil
        }
        return environment
    }

    /// Returns the environment once the loader is ready, or `nil` as soon as the calling task is cancelled (the wait
    /// resumes on cancellation too, so `TerminalSurface.terminate()` ends it at once).
    func shellEnvironment() async -> ShellEnvironment? {
        while !Task.isCancelled {
            if let readyEnvironment {
                return readyEnvironment
            }
            let wait = ResumeOnceContinuation()
            await withTaskCancellationHandler {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    wait.set(continuation)
                    withObservationTracking {
                        _ = readyEnvironment
                    } onChange: {
                        wait.resume()
                    }
                }
            } onCancel: {
                wait.resume()
            }
        }
        return nil
    }

    var appearance: TerminalAppearance {
        TerminalAppearance(
            fontName: appearanceSettings.resolvedTerminalFontName,
            fontSize: appearanceSettings.terminalFontSize,
            theme: appearanceSync.theme,
            cursor: appearanceSettings.terminalCursor
        )
    }

    func open(_: TerminalEditorLink) -> Bool {
        false
    }

    var securesPasswordPrompts: Bool {
        settings.value(for: AppSettings.terminalSecureInputAtPasswordPrompts)
    }

    var shellIntegration: Result<ShellIntegrationSetup, ShellIntegrationError>? {
        configurationFactory.shellIntegration()
    }

    func sessionConfiguration(
        environment: ShellEnvironment, embed: TerminalEmbedConfiguration, launch: TerminalSurfaceLaunch
    ) -> TerminalConfiguration {
        configurationFactory.configuration(
            for: environment,
            theme: appearanceSync.theme,
            workingDirectory: embed.workingDirectory,
            startupCommand: launch.startupCommand,
            restoredScrollback: launch.restoredScrollback
        )
    }
}
