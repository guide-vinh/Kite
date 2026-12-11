import CoreKit
import Foundation
import TerminalUI

/// Each tab's `TerminalSurface` (TEMB step 3): made with Kite's host and session provider, its sessions wired into the
/// panel.
///
/// Callback order of a new session, unchanged from before the surfaces: the surface sets `onExit` (the tab's exit
/// status) first, then `wireSession` sets and chains the rest in the order below; several chain the callback set
/// before them, which still runs first. Then the session is shown, the tab's own state starts over, and it starts.
extension TerminalTabsViewModel {
    /// A tab in `workingDirectory` (`nil` = the project root) whose surface wires every new session into this panel.
    func makeTab(workingDirectory: URL?) -> TerminalTab {
        var configuration = TerminalEmbedConfiguration(
            loggerSubsystem: loggerSubsystem, workingDirectory: workingDirectory ?? projectRoot
        )
        configuration.projectRoot = projectRoot
        let surface = TerminalSurface(
            configuration: configuration, host: host, sessionProvider: sessionProvider, logger: logger
        )
        let tab = TerminalTab(workingDirectory: workingDirectory, surface: surface)
        surface.prepareSession = { [weak self, weak tab] session in
            guard let self, let tab else {
                return
            }
            wireSession(session, in: tab)
        }
        return tab
    }

    /// Starts a new session in `tab` (its surface makes, wires, shows and starts it, or shows why not).
    /// - Parameter startupCommand: the line typed at the new shell's first prompt, New AI Session's only.
    func launch(in tab: TerminalTab, environment: ShellEnvironment, startupCommand: String? = nil) {
        tab.surface.start(
            in: environment,
            launch: TerminalSurfaceLaunch(
                startupCommand: startupCommand, restoredScrollback: tab.takeRestoredScrollback()
            )
        )
    }

    /// The panel's callbacks of `session`, in this fixed order (after the surface's `onExit`).
    private func wireSession(_ session: any TerminalSession, in tab: TerminalTab) {
        wireBell(of: session, in: tab)
        commandRecorder?.observe(session)
        wireShellIntegrationStatus(of: session, in: tab) // After the recorder: chains its callback.
        wireAgentState(of: session, in: tab) // Chains the bell, input, command and exit callbacks.
        wireViewportMovability(of: session, in: tab) // After the agent state, which sets `onAgentSignal`.
        wireSecretPrompt(of: session, in: tab) // Chains the input, output and exit callbacks.
    }

    /// Starts a new session with the same configuration in the same tab (same id and position). Always a plain
    /// shell: a startup command is one-shot, so restarting a New AI Session tab does not type it again.
    func restart(id: UUID) {
        guard let environment, !isClosed, let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        tab.surface.terminate()
        launch(in: tab, environment: environment)
        checkSecretPromptNow()
    }
}
