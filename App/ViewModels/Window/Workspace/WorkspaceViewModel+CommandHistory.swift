import CoreKit
import Foundation

/// The workspace's command history (brief 49 Peer 2, FR-TERM-20/21): its terminal panel records every tab's commands
/// into the project's history, and the Command History card puts one back at the active tab's prompt.
extension WorkspaceViewModel {
    /// The card of `project`; also gives `terminal` the recorder of the project's history (while
    /// `terminal.commandHistory` is on).
    static func makeCommandHistory(
        project: Project,
        services: WorkspaceServices,
        terminal: TerminalTabsViewModel
    ) -> CommandHistoryViewModel {
        let settings = services.settings
        terminal.commandRecorder = CommandHistoryRecorder(store: services.commandHistory, project: project.url) {
            settings.value(for: AppSettings.terminalCommandHistory)
        }
        return CommandHistoryViewModel(store: services.commandHistory, project: project.url, settings: settings)
    }

    /// File > Command History… and its key: closes the other cards (nothing while git runs), shows the terminal panel
    /// when hidden (a maximized terminal stays maximized) unless the acting tab is in the editor area or the terminals
    /// are editor tabs, and opens the card.
    func showCommandHistory() {
        guard !branchPopup.isRunning else { return }
        dismissProjectSwitcher?()
        dismissPopupCards()
        if terminal.actingTab?.isInEditorArea != true, !terminal.showsTerminalsAsTabs {
            toolWindows.show(.terminal)
        }
        commandHistory.present()
    }

    /// Return in the card: `text` goes to the acting tab's prompt (`TerminalTabsViewModel.actingTab`: the terminal
    /// focused last, in the panel or the editor area; a new tab first when there is none), never run, and that tab
    /// takes the keyboard.
    func insertFromHistory(_ text: String) {
        if terminal.tabs.isEmpty {
            guard terminal.openTab(workingDirectory: nil) != nil else { return } // The environment is still loading.
        }
        terminal.actingTab?.session?.insert(text: text)
        focusActingTerminal()
    }

    /// Wires the card and the recorder to the terminal (called once from `init`).
    func connectCommandHistory() {
        commandHistory.activeStatus = { [weak self] in
            self?.terminal.actingTab?.session?.shellIntegrationStatus
        }
        commandHistory.installError = { [weak self] in
            self?.environmentLoader.shellIntegrationError
        }
        commandHistory.onInsert = { [weak self] text in
            self?.insertFromHistory(text)
        }
        terminal.commandRecorder?.onRecorded = { [weak self] in
            self?.commandHistory.historyChanged()
        }
        terminal.commandRecorder?.onStatusChange = { [weak self] in
            self?.commandHistory.refreshNotice()
        }
    }
}
