import CoreKit
import Foundation

/// New AI Session: a new terminal tab in the project root that types the AI command-line tool at the shell's first
/// prompt, inside the user's shell, so the tab stays a usable shell when the tool exits. Detection (the sparkle, the
/// rail) is `+Claude`'s, unchanged.
///
/// The Settings value is the only source of the typed line (brief 40 "Safety"). Order: validate, await the availability
/// check, then open the tab. A tool that is not found still opens a tab, with no command and a notice.
extension TerminalTabsViewModel {
    /// `true` while New AI Session waits for its tool check (brief 41 B3: the busy state).
    var isCheckingAITool: Bool {
        aiToolBeingChecked != nil
    }

    /// Whether the button and the menu item are enabled: a tab can open and no check is running.
    var canStartAISession: Bool {
        canCreateTab && !isCheckingAITool
    }

    /// The menu item, the button and the shortcut.
    func newAISession() {
        Task {
            await startAISession()
        }
    }

    /// Does nothing while new tabs cannot be opened, or while an earlier trigger is still in its check.
    func startAISession() async {
        guard canStartAISession else {
            return
        }
        aiSessionNotice = nil
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: aiSession.settings.value(for: AppSettings.aiSessionCommand))
        } catch {
            showAISessionNotice(.invalidCommand(message: error.localizedDescription))
            onUserOpenedTab?() // No tab opens, but a hidden panel must come up to show why.
            return
        }
        let availability = await toolAvailability(of: command)
        // The window may have closed, or the environment changed, during the await.
        guard canCreateTab, makeRoomForUserTab() else {
            return
        }
        let isMissing = availability == .notFound
        guard openTab(workingDirectory: nil, startupCommand: isMissing ? nil : command.line) else {
            return
        }
        onUserOpenedTab?()
        if isMissing, let name = command.toolNameToCheck {
            showAISessionNotice(.toolNotFound(name: name))
        }
    }

    func dismissAISessionNotice() {
        aiSessionNotice = nil
    }

    /// `.undetermined` when the command cannot be looked up by name: the shell decides what it runs. The check (at most
    /// the locator's timeout) is the only wait, so the busy state covers it and is cleared whatever the answer.
    private func toolAvailability(of command: AISessionCommand) async -> AIToolAvailability {
        guard let name = command.toolNameToCheck, let environment else {
            return .undetermined
        }
        aiToolBeingChecked = name
        defer { aiToolBeingChecked = nil }
        return await aiSession.toolLocator.availability(of: name, in: environment)
    }

    private func showAISessionNotice(_ notice: AISessionNotice) {
        aiSessionNotice = notice
        aiSession.announcer.announce(notice.text())
    }
}
