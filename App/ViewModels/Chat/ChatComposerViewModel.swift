import CoreKit
import Foundation
import Observation

/// The composer at the bottom of one tab's Chat (CHATSEND): its draft, sending it into the tab's own terminal session
/// and Stop. Sending pastes the message at Claude Code's prompt (bracketed, so several lines arrive as one prompt),
/// waits `Timing.chatComposerReturnDelay` and presses Return, through the terminal's shared path
/// (`TerminalTabsViewModel+ClaudePrompt`), which types only while Claude Code runs in the tab's foreground. Nothing
/// goes to the network.
///
/// The message is not added to the list: it shows when the transcript does. Meanwhile "Sending…" shows, until a newer
/// prompt than the one shown at the send appears or `Timing.chatComposerSendingTimeout` passes. The text is never
/// logged or stored; an unsent draft lives while the tab does (`TerminalChatViewModel.keptDrafts`).
@MainActor
@Observable
final class ChatComposerViewModel {
    struct Actions {
        /// Pastes the text at Claude Code's prompt as one bracketed paste, or says why nothing was typed.
        var insert: @MainActor (String) async -> ClaudePromptPaste
        /// Presses a key in the session while Claude Code runs; `false` when nothing was pressed.
        var press: @MainActor (TerminalSessionKey) async -> Bool
        var sleep: @Sendable (Duration) async throws -> Void
    }

    var draft = ""
    private(set) var isSubmitting = false
    /// The newest prompt shown when the last message went out (`.some(nil)`: none yet); "Sending…" while it is still
    /// the newest.
    private(set) var pendingAfterPrompt: String??
    private(set) var error: ChatComposerError?
    /// Grows each time the composer should take the keyboard (the Chat opened).
    private(set) var focusRequest = 0

    @ObservationIgnored private let actions: Actions
    @ObservationIgnored private var pendingTimeout: Task<Void, Never>?
    /// The latest send and Stop (tests await them).
    @ObservationIgnored private(set) var sendTask: Task<Void, Never>?
    @ObservationIgnored private(set) var stopTask: Task<Void, Never>?

    init(actions: Actions) {
        self.actions = actions
    }

    func rules(for activity: ChatComposerRules.Activity) -> ChatComposerRules {
        ChatComposerRules(draft: draft, activity: activity, isSubmitting: isSubmitting)
    }

    /// Whether "Sending…" shows, given the newest prompt the Chat shows now.
    func isSending(lastPromptID: String?) -> Bool {
        isSubmitting || pendingAfterPrompt.map { $0 == lastPromptID } == true
    }

    func requestFocus() {
        focusRequest += 1
    }

    /// Sends the draft when the rules allow it; returns the task (nil: nothing sent). The draft empties at once and
    /// comes back if nothing reached the session.
    @discardableResult
    func send(activity: ChatComposerRules.Activity, lastPromptID: String?) -> Task<Void, Never>? {
        let rules = rules(for: activity)
        guard rules.canSend, let message = rules.message else {
            return nil
        }
        let original = draft
        draft = ""
        error = nil
        isSubmitting = true
        let task = Task { [weak self] in
            guard let self else {
                return
            }
            let failure = await submit(message)
            isSubmitting = false
            if let failure {
                error = failure
                if draft.isEmpty {
                    draft = original
                }
                return
            }
            markPending(after: lastPromptID)
        }
        sendTask = task
        return task
    }

    /// Stop: Esc in the session, which interrupts Claude Code's turn. Returns the task.
    @discardableResult
    func stop() -> Task<Void, Never> {
        error = nil
        let task = Task { [weak self] in
            guard let self else {
                return
            }
            if await !actions.press(.escape) {
                error = .stopNotSent
            }
        }
        stopTask = task
        return task
    }

    func dismissError() {
        error = nil
    }

    /// The Chat closed: the draft and any state go with it.
    func close() {
        pendingTimeout?.cancel()
        sendTask?.cancel()
        draft = ""
        pendingAfterPrompt = nil
        error = nil
    }

    /// Paste, pause, Return; `nil` when all went out, else why not.
    private func submit(_ message: String) async -> ChatComposerError? {
        switch await actions.insert(message) {
        case .pasted: break
        case .claudeNotRunning: return .claudeNotRunning
        case .notBracketed: return .pasteNotBracketed
        }
        do {
            try await actions.sleep(Timing.chatComposerReturnDelay)
        } catch {
            return .claudeNotRunning // Cancelled: the Chat closed before the Return; the paste stays unsent.
        }
        return await actions.press(.returnKey) ? nil : .claudeNotRunning
    }

    private func markPending(after lastPromptID: String?) {
        pendingAfterPrompt = .some(lastPromptID)
        pendingTimeout?.cancel()
        let sleep = actions.sleep
        pendingTimeout = Task { [weak self] in
            do {
                try await sleep(Timing.chatComposerSendingTimeout)
            } catch {
                return // A newer send replaced this timeout, or the Chat closed.
            }
            self?.pendingAfterPrompt = nil
        }
    }
}
