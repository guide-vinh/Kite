import CoreKit
import Foundation
import Observation

/// The composer at the bottom of one tab's Chat (CHATSEND): its draft, sending it into the tab's own terminal session
/// and Stop. Sending pastes the message at Claude Code's prompt (bracketed, so several lines arrive as one prompt),
/// waits `Timing.chatComposerReturnDelay` and presses Return, through the terminal's shared path
/// (`TerminalTabsViewModel+ClaudePrompt`), which types only while Claude Code runs in the tab's foreground and returns
/// from the paste once Claude Code answered it with output. A send, once started, always runs to its Return: closing
/// the Chat meanwhile (Show Terminal right after ↩) does not cancel it, so a user's Return is never lost. Nothing goes
/// to the network.
///
/// The message is not added to the list: it shows when the transcript does. Meanwhile "Sending…" shows, until a newer
/// prompt than the one shown at the send appears or `Timing.chatComposerSendingTimeout` passes. The text is never
/// logged or stored; an unsent draft lives while the tab does (`TerminalChatViewModel.keptDrafts`).
///
/// Images (CHATIMAGE): pasted or dropped images wait as `attachments` and go with the next message, their paths after
/// its text in the same paste (`ChatComposerPayload`); pasted image data is written to a temp file at the send
/// (`Actions.saveImage`), a dropped file is sent by its own path.
@MainActor
@Observable
final class ChatComposerViewModel {
    struct Actions {
        /// Pastes the text at Claude Code's prompt as one bracketed paste, or says why nothing was typed.
        var insert: @MainActor (String) async -> ClaudePromptPaste
        /// Presses a key in the session while Claude Code runs; `false` when nothing was pressed.
        var press: @MainActor (TerminalSessionKey) async -> Bool
        var sleep: @Sendable (Duration) async throws -> Void
        /// Writes a pasted image to a temp file of the app's own and returns its URL (`ChatImageStoring`).
        var saveImage: @Sendable (Data, ChatImageFormat) async throws -> URL
    }

    var draft = ""
    /// Images that go with the next message, in the order they were added.
    private(set) var attachments: [ChatImageAttachment] = []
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
        ChatComposerRules(
            draft: draft, activity: activity, isSubmitting: isSubmitting, attachmentCount: attachments.count
        )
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
        guard rules.canSend else {
            return nil
        }
        let message = rules.message
        let original = draft
        let images = attachments
        draft = ""
        attachments = []
        error = nil
        isSubmitting = true
        let task = Task { [weak self] in
            guard let self else {
                return
            }
            let failure = await submit(message, images: images)
            isSubmitting = false
            if let failure {
                error = failure
                if draft.isEmpty {
                    draft = original
                }
                if attachments.isEmpty {
                    attachments = images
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

    /// What a paste or a drop brought (`ChatImagePasteboardReader`); `false` when it held no image, so the text view
    /// pastes it as text.
    func take(_ outcome: ChatImagePasteboardReader.Outcome) -> Bool {
        switch outcome {
        case .notImages:
            return false
        case let .images(images):
            attachments += images
            error = nil
        case let .rejected(failure):
            error = failure
        }
        return true
    }

    func removeAttachment(id: ChatImageAttachment.ID) {
        attachments.removeAll { $0.id == id }
    }

    /// The Chat closed: the draft and any state go with it.
    /// A send under way is not cancelled: its paste is already at the prompt, and its Return must follow.
    func close() {
        pendingTimeout?.cancel()
        draft = ""
        attachments = []
        pendingAfterPrompt = nil
        error = nil
    }

    /// Paste, pause, Return; `nil` when all went out, else why not.
    private func submit(_ message: String?, images: [ChatImageAttachment]) async -> ChatComposerError? {
        var paths: [String] = []
        for image in images {
            switch image.source {
            case let .file(url):
                paths.append(url.path(percentEncoded: false))
            case let .pasted(data, format):
                do {
                    let file = try await actions.saveImage(data, format)
                    paths.append(file.path(percentEncoded: false))
                } catch {
                    return .imageNotSaved
                }
            }
        }
        guard let text = ChatComposerPayload.text(message: message, imagePaths: paths) else {
            return nil
        }
        switch await actions.insert(text) {
        case .pasted: break
        case .claudeNotRunning: return .claudeNotRunning
        case .notBracketed: return .pasteNotBracketed
        }
        do {
            try await actions.sleep(Timing.chatComposerReturnDelay)
        } catch {
            // Only a cancelled sleep throws, and nothing cancels a send (`close()` lets it finish): the paste is at the
            // prompt, so Return still follows rather than leave it unsent.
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
