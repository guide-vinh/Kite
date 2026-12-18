import CoreKit
import Foundation
import Observation
import os

/// The commit area of one workspace (git spec §6): the draft, the commit, its success toast and its failure card.
/// `+Amend` holds the Amend toggle and `+Merge` the merge message.
///
/// The draft lives here, so it survives refreshes, tab switches and a rejected commit. A commit runs off the main
/// thread and at most one runs at a time. Git's output goes to `failure` only: `log` takes fixed events, and nothing
/// here reports to the window's error banner, so the output cannot reach either.
@MainActor
@Observable
final class CommitViewModel: QuickOpenFieldModel {
    /// The field's text; remembered per repository (`+Draft`).
    var draft = "" {
        didSet {
            if draft != oldValue {
                persistDraft()
            }
        }
    }

    /// The field has the keyboard (its ring, ⌘↩).
    var isFieldFocused = false
    private(set) var isCommitting = false
    /// The failure card; dismissed by its × and by the next commit that succeeds.
    var failure: CommitFailure?
    /// The success toast, while it shows.
    private(set) var success: CommitSuccess?
    /// The field should take the keyboard (Git > Commit…, Edit message); it says when it did, or when it next appears.
    private(set) var wantsFieldFocus = false
    var amend = CommitAmendFlow()

    /// The amend card is about to ask: closes the window's other cards; `false` when it must not open now.
    @ObservationIgnored var makeRoomForCard: (@MainActor () -> Bool)?
    /// Gives the keyboard back to the view that had it before the card (set by the card's hidden field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?
    /// Gives the keyboard back to the view the message field took it from; `false` when it cannot (set by the field).
    @ObservationIgnored var returnFieldFocus: (@MainActor () -> Bool)?
    /// Where the keyboard goes when the field cannot give it back (the workspace: the tool windows' `focusFallback`).
    @ObservationIgnored var focusFallback: (@MainActor () -> Void)?
    @ObservationIgnored var log: @MainActor (CommitLogEvent) -> Void

    @ObservationIgnored let git: GitPanelViewModel
    @ObservationIgnored private let pasteboard: any PasteboardWriting
    @ObservationIgnored private let announcer: any ProjectRailAnnouncing
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private(set) var service: (any GitCommitting)?
    /// The trust step before a commit (GITTRUST) and the project whose window shows it; `nil`: commits without asking.
    @ObservationIgnored private var trust: (gate: RepositoryTrustGate, origin: URL)?
    @ObservationIgnored private var commitTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored var amendTask: Task<Void, Never>?
    @ObservationIgnored var mergeTask: Task<Void, Never>?
    /// The merge in progress was looked at: a later refresh fills nothing, whatever the field holds.
    @ObservationIgnored var hasSeenMerge = false
    /// The text the merge message put in the field.
    @ObservationIgnored var prefilledMessage: String?
    /// Where the draft is remembered (`+Draft`); `nil`: nowhere.
    @ObservationIgnored let drafts: (any SettingsStore)?
    /// The repository the draft belongs to, from its first status.
    @ObservationIgnored var draftRepository: URL?

    init(
        git: GitPanelViewModel,
        pasteboard: any PasteboardWriting,
        announcer: any ProjectRailAnnouncing,
        logger: Logger,
        drafts: (any SettingsStore)? = nil,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.git = git
        self.drafts = drafts
        self.pasteboard = pasteboard
        self.announcer = announcer
        self.sleep = sleep
        log = { logger.info("\($0.rawValue, privacy: .public)") }
        git.onCommitStateChange = { [weak self] state in
            self?.statusChanged(state)
        }
    }

    /// Git became available (the shell environment is ready). `trust`: the trust step and the project whose window
    /// shows it (GITTRUST).
    func attach(_ service: any GitCommitting, trust: (gate: RepositoryTrustGate, origin: URL)? = nil) {
        self.service = service
        self.trust = trust
    }

    var presentation: GitStatusPresentation? {
        if case let .ready(presentation) = git.state {
            return presentation
        }
        return nil
    }

    /// There is a repository to commit to (Git > Commit…).
    var isAvailable: Bool {
        presentation != nil
    }

    var metrics: CommitMessageMetrics {
        CommitMessageMetrics(message: draft)
    }

    /// Why the button is disabled (its tooltip, and a line under it for conflicts and nothing staged); `nil` while a
    /// commit runs or when it can commit (UX2-24).
    var blocker: CommitBlocker? {
        guard !isCommitting else { return nil }
        return CommitBlocker(metrics: metrics, presentation: presentation, isAmending: amend.amended != nil)
    }

    var canCommit: Bool {
        !isCommitting && CommitEnablement.canCommit(
            metrics: metrics, presentation: presentation, isAmending: amend.amended != nil
        )
    }

    /// The button, ⌘↩. Amends only with `amend.amended`, which only the card's confirmation sets.
    func commit() {
        guard canCommit, let service, let root = presentation?.repositoryRoot else { return }
        isCommitting = true
        let message = draft
        let replaced = amend.amended
        commitTask = Task { [weak self] in
            await self?.run(message: message, replacing: replaced, service: service, root: root)
        }
    }

    /// Waits until the running commit has finished and the panel has refreshed (tests).
    func waitUntilIdle() async {
        await commitTask?.value
        await amendTask?.value
        await git.waitUntilIdle()
        await mergeTask?.value
    }

    func requestFocus() {
        wantsFieldFocus = true
    }

    func fieldTookFocus() {
        wantsFieldFocus = false
    }

    /// The card's Copy output: all of it, not only what the card shows.
    func copyOutput() {
        if let output = failure?.output {
            pasteboard.write(output)
        }
    }

    func dismissFailure() {
        failure = nil
    }

    private func run(
        message: String,
        replacing replaced: GitCommitSummary?,
        service: any GitCommitting,
        root: URL
    ) async {
        do throws(GitError) {
            if let replaced, try await service.lastCommit(in: root)?.oid != replaced.oid {
                amend.apply(.finish)
                failure = CommitFailure(title: .amendStale)
            } else if let committer = try await trusted(service, root: root) {
                let result = try await committer.commit(message: message, amend: replaced != nil, in: root)
                succeeded(result, message: message)
            }
        } catch {
            await failed(error, service: service, root: root)
        }
        isCommitting = false
        git.requestRefresh()
    }

    /// The service the commit runs with after the trust step; `nil` when the user cancelled (nothing runs or shows).
    private func trusted(_ service: any GitCommitting, root: URL) async throws(GitError) -> (any GitCommitting)? {
        guard let trust else { return service }
        return try await trust.gate.authorize(.commit, in: root, origin: trust.origin).service(service)
    }

    private func succeeded(_ result: GitCommitResult, message: String) {
        log(.committed)
        failure = nil
        amend.apply(.finish)
        prefilledMessage = nil
        draft = ""
        returnKeyboardAfterCommit()
        let summary = CommitMessageMetrics(message: message).summary
        let shortOID = String(result.oid.prefix(Limits.shortObjectIDLength))
        showSuccess(CommitSuccess(shortOID: shortOID, subject: summary))
    }

    /// UX1-17: the emptied field gives the keyboard back to the view it took it from (in the Claude Code loop, the
    /// terminal), else to the focus fallback. Only while the field still has it: a user who moved on during the commit
    /// keeps that focus. A failed commit keeps the keyboard in the field, with the draft, to fix the message.
    private func returnKeyboardAfterCommit() {
        guard isFieldFocused else { return }
        if returnFieldFocus?() != true {
            focusFallback?()
        }
    }

    private func failed(_ error: GitError, service: any GitCommitting, root: URL) async {
        log(.commitFailed)
        var card = CommitFailure(title: .rejected)
        if case let .commitFailed(output) = error {
            card.output = output
            if await isIdentityMissing(service: service, root: root) {
                card.message = .identityHint
            }
        } else {
            card.message = .error(error)
        }
        failure = card
    }

    /// A failed check only means no hint: git's own output is on the card anyway.
    private func isIdentityMissing(service: any GitCommitting, root: URL) async -> Bool {
        do throws(GitError) {
            return try await !service.isIdentityConfigured(in: root)
        } catch {
            log(.identityCheckFailed)
            return false
        }
    }

    /// Shows the toast and tells VoiceOver: an element that appears is not spoken by itself.
    private func showSuccess(_ shown: CommitSuccess) {
        success = shown
        // Process language: VoiceOver speaks the app's language; nothing on screen shows this string.
        announcer.announce(GitCommitText.success(shown.shortOID, subject: shown.subject))
        toastTask?.cancel()
        toastTask = Task { [weak self, sleep] in
            do {
                try await sleep(.seconds(Timing.commitToastFadeIn) + Timing.commitToast)
            } catch {
                return // A newer commit replaced this one.
            }
            if self?.success == shown {
                self?.success = nil
            }
        }
    }

    private func statusChanged(_ state: GitPanelState) {
        guard case let .ready(presentation) = state else { return }
        restoreDraft(in: presentation.repositoryRoot)
        reconcileAmend(with: presentation)
        reconcileMerge(with: presentation)
    }

    // MARK: Card keys (`QuickOpenFieldModel`; the amend card's hidden field has the keyboard)

    /// The card has no text: the hidden field's typing goes nowhere.
    var query: String {
        get { "" }
        set {} // swiftlint:disable:this unused_setter_value
    }

    func moveSelection(by _: Int) {}

    /// ↩ does nothing: ⌘↩ confirms and esc cancels, as the card's key caps say.
    func confirm() {}

    /// Esc.
    func dismiss() {
        cancelAmend()
    }

    /// ⌘↩.
    func confirmAlternate() -> Bool {
        confirmAmend()
        return true
    }
}
