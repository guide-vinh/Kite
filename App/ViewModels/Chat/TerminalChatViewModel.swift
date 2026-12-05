import CoreKit
import Foundation
import Observation

/// The Chat of each terminal tab of one workspace (CHATVIEW, design §9): which tabs have it open, which are maximized
/// (beside the terminal), and the actions of the tab bar's toggle, A's "Terminal | Chat" control, ⌃⌘C and the pane
/// header. Each open tab owns a `ChatViewModel` (made when it opens, closed and dropped when it closes, when its tab
/// closes and when the workspace closes: content is read only while a Chat is open, ADR 2026-12-02). While any Chat is
/// open a poll (`+Poll`, `Timing.chatFactsPollInterval`) reads those tabs' session facts and hands them to their
/// Chat, so `/clear` and `/resume` switch files and "Working · tool" follows, also with the menu bar and board closed.
///
/// The toggle acts only on a tab running local Claude Code, or to close an open Chat (`ChatToggleAvailability`).
@MainActor
@Observable
final class TerminalChatViewModel {
    /// The open Chats by tab.
    private(set) var chats: [UUID: ChatViewModel] = [:]
    /// The tabs whose pane (beside the terminal) is maximized over the whole terminal area.
    private(set) var maximizedTabIDs: Set<UUID> = []
    /// The open Chats' composers by tab (CHATSEND, `+Composer`).
    private(set) var composers: [UUID: ChatComposerViewModel] = [:]
    /// The unsent draft of each tab whose Chat closed with one (audit 0.1.10 D3): back in the composer when the Chat
    /// opens again (Show Terminal, the Terminal | Chat control), until it is sent or emptied, or the tab closes. Memory
    /// only, never logged.
    @ObservationIgnored private(set) var keptDrafts: [UUID: String] = [:]
    /// The app's Chat settings (layout, Claude Code folder).
    let settings: ChatSettingsViewModel

    @ObservationIgnored let terminal: TerminalTabsViewModel
    @ObservationIgnored let services: WorkspaceChatServices
    /// Opens a linked file in the editor; shows a row's image in the image viewer (set by the workspace).
    @ObservationIgnored var onOpenFile: (@MainActor (ChatFileLink) -> Void)?
    @ObservationIgnored var onOpenImage: (@MainActor (DecodedImage, String) -> Void)?
    /// Whether the container that hosts a tab (and its Chat) is on screen, and bringing it there (set by the workspace,
    /// ADR 2026-12-05 reveal-the-host-container); by default every host is shown.
    @ObservationIgnored var isHostShown: @MainActor (UUID) -> Bool = { _ in true }
    @ObservationIgnored var revealHost: @MainActor (UUID) -> Void = { _ in }
    /// The tab's agent process and working folder; replaced in tests and renders (default: the tab's session).
    @ObservationIgnored var agentProcess: @MainActor (TerminalTab) async -> AgentProcessIdentity? = { tab in
        await (tab.session as? any AgentProcessReporting)?.agentProcess()
    }

    @ObservationIgnored var workingFolder: @MainActor (TerminalTab) async -> URL?
    /// The running poll (`+Poll`); `nil` while no Chat is open.
    @ObservationIgnored var pollTask: Task<Void, Never>?

    init(terminal: TerminalTabsViewModel, services: WorkspaceChatServices) {
        self.terminal = terminal
        self.services = services
        settings = services.settings
        let root = terminal.projectRoot
        workingFolder = { tab in
            await tab.session?.shellWorkingDirectory() ?? tab.lastKnownFolder ?? tab.workingDirectory ?? root
        }
    }

    var layout: ChatLayout {
        settings.layout
    }

    func chat(forTab id: UUID) -> ChatViewModel? {
        chats[id]
    }

    func isOpen(_ id: UUID) -> Bool {
        chats[id] != nil
    }

    func isMaximized(_ id: UUID) -> Bool {
        maximizedTabIDs.contains(id)
    }

    func availability(ofTab id: UUID?) -> ChatToggleAvailability {
        guard let id, terminal.tabs.contains(where: { $0.id == id }) else {
            return .noTab
        }
        return ChatToggleAvailability(hasTab: true, isClaudeTab: terminal.isClaudeTab(id), isOpen: isOpen(id))
    }

    /// The selected tab's toggle (⌃⌘C, the menu item, the tab bar control).
    var selectedAvailability: ChatToggleAvailability {
        availability(ofTab: terminal.selectedTabID)
    }

    /// The toggle of the tab the menu acts on (⌃⌘C, View > Toggle Chat): a terminal in the editor area while it is the
    /// acting one (`TerminalTabsViewModel.actingTabID`, TERMTAB), else the panel's selected tab.
    var actingAvailability: ChatToggleAvailability {
        availability(ofTab: terminal.actingTabID)
    }

    /// Whether the selected tab's Chat is open.
    var isSelectedOpen: Bool {
        terminal.selectedTabID.map(isOpen) ?? false
    }

    // MARK: Actions

    /// The panel header's control: the selected tab's Chat on or off.
    func toggleSelected() {
        if let id = terminal.selectedTabID {
            toggle(id)
        }
    }

    /// ⌃⌘C and the menu item: the acting tab's Chat on or off (`actingAvailability`).
    func toggleActing() {
        guard let id = terminal.actingTabID else {
            return
        }
        guard isHostShown(id) else {
            // CROSSMODE F8: the tab's container is hidden (panel closed, a pane maximized): it comes on screen with
            // the Chat open, never toggled out of sight.
            revealHost(id)
            open(id)
            return
        }
        toggle(id)
    }

    /// Opens the tab's Chat, or closes it when open; nothing when the toggle is not available.
    func toggle(_ id: UUID) {
        if isOpen(id) {
            close(id)
        } else {
            open(id)
        }
    }

    /// Opens the tab's Chat (a new view model, reading its session); returns the locate task, `nil` when nothing
    /// opened (not a Claude Code tab, or already open).
    @discardableResult
    func open(_ id: UUID) -> Task<Void, Never>? {
        guard availability(ofTab: id) == .available, !isOpen(id),
              let tab = terminal.tabs.first(where: { $0.id == id })
        else {
            return nil
        }
        let chat = services.views.make()
        chat.onOpenFile = { [weak self] link in self?.onOpenFile?(link) }
        chat.onOpenImage = { [weak self] image, name in self?.onOpenImage?(image, name) }
        chats[id] = chat
        let composer = makeComposer(forTab: id)
        composer.draft = keptDrafts.removeValue(forKey: id) ?? ""
        composer.requestFocus()
        composers[id] = composer
        startPolling()
        return chat.open(for: source(of: tab))
    }

    /// Closes the tab's Chat: reading stops and what was read is forgotten; an unsent draft is kept for the tab.
    func close(_ id: UUID) {
        guard let chat = chats.removeValue(forKey: id) else {
            return
        }
        chat.close()
        if let composer = composers.removeValue(forKey: id) {
            keptDrafts[id] = composer.draft.isEmpty ? nil : composer.draft
            composer.close()
        }
        maximizedTabIDs.remove(id)
        stopPollingIfIdle()
    }

    /// The pane header's Maximize / Restore (beside the terminal only).
    func toggleMaximized(_ id: UUID) {
        guard isOpen(id), layout == .besideTerminal else {
            return
        }
        if maximizedTabIDs.contains(id) {
            maximizedTabIDs.remove(id)
        } else {
            maximizedTabIDs.insert(id)
        }
    }

    /// A's control: shows the terminal (closing the Chat) or the Chat (opening it).
    func show(chat: Bool, inTab id: UUID) {
        if chat {
            open(id)
        } else {
            close(id)
        }
    }

    /// The states' Show in Terminal: a maximized pane goes back beside the terminal; otherwise the Chat closes.
    func showTerminal(_ id: UUID) {
        if isMaximized(id), layout == .besideTerminal {
            maximizedTabIDs.remove(id)
        } else {
            close(id)
        }
    }

    /// The composer's "waiting for a choice" notice: the tab's terminal shows (a maximized pane goes back beside it; in
    /// place of the terminal, the Chat closes); the view then gives the terminal the keyboard.
    func revealTerminal(_ id: UUID) {
        if layout == .inPlaceOfTerminal {
            close(id)
        } else {
            maximizedTabIDs.remove(id)
        }
    }

    /// The not-found state's Choose Folder…: a chosen folder becomes the Claude Code folder, and the tab's Chat looks
    /// again at once. Returns the task (tests await it).
    @discardableResult
    func chooseFolder(forTab id: UUID) -> Task<Void, Never> {
        Task { [weak self] in
            guard let self, await settings.chooseClaudeFolder(), let chat = chats[id] else {
                return
            }
            await chat.refresh(facts: nil)?.value
        }
    }

    /// The tab closed: its Chat closes with it (privacy ADR).
    func tabClosed(_ id: UUID) {
        close(id)
        keptDrafts.removeValue(forKey: id)
    }

    /// The workspace is going away: every Chat closes.
    func closeAll() {
        for id in Array(chats.keys) {
            close(id)
        }
        keptDrafts.removeAll()
        pollTask?.cancel()
        pollTask = nil
    }

    func source(of tab: TerminalTab) -> ChatTabSource {
        ChatTabSource(
            agentProcess: { [weak self, weak tab] in
                guard let self, let tab else {
                    return nil
                }
                return await agentProcess(tab)
            },
            workingFolder: { [weak self, weak tab] in
                guard let self, let tab else {
                    return nil
                }
                return await workingFolder(tab)
            }
        )
    }
}
