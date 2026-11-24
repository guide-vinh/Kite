import CoreKit
import Foundation
import Observation

/// The Command History card of one project window (brief 49 Peer 2, FR-TERM-21): the project's remembered commands,
/// newest first, filtered as the user types (`CommandHistoryFilter`). ↑/↓ move the selection (clamped), Return puts
/// the selected command at the active terminal tab's prompt without running it (`onInsert`, which also focuses the
/// tab and opens one when there is none), Esc or a click outside closes, ⌘⌫ forgets the selected command. A note
/// says when no new command can come (`CommandHistoryNotice`); an unreadable history shows its error with Clear
/// History…. Clearing always asks first (`requestClear()`, then `confirmClear()`).
@MainActor
@Observable
final class CommandHistoryViewModel: QuickOpenFieldModel {
    private(set) var isPresented = false
    var query = "" {
        didSet {
            if query != oldValue {
                applyFilter()
            }
        }
    }

    /// The project's entries, newest first, as last read.
    private(set) var entries: [CommandHistoryEntry] = []
    /// `entries` matching `query`.
    private(set) var rows: [CommandHistoryEntry] = []
    private(set) var selectedIndex = 0
    /// Set once the shown history has been read.
    private(set) var isLoaded = false
    private(set) var loadError: CommandHistoryError?
    /// Why no new command may come, read when the card opens and when a session's status changes.
    private(set) var notice: CommandHistoryNotice?
    /// The Clear History confirmation is shown.
    private(set) var isConfirmingClear = false
    /// A failed remove or clear, shown in an alert until dismissed.
    private(set) var failureMessage: String?

    /// The terminal panel's frame in the window (set by its probe, `WindowFrameProbe`; `nil` while it is not shown):
    /// the card sits on it (UX2-06).
    @ObservationIgnored var panelFrameProvider: (@MainActor () -> CGRect?)?
    /// `nil` (the app under test): an empty history that records nothing.
    @ObservationIgnored let store: (any CommandHistoryStore)?
    @ObservationIgnored let project: URL
    @ObservationIgnored private let settings: any SettingsStore
    /// The active terminal tab's shell integration status; `nil` without a tab (set by the workspace).
    @ObservationIgnored var activeStatus: @MainActor () -> ShellIntegrationStatus? = { nil }
    /// This app run's shell integration install error, if the install failed (S2; set by the workspace).
    @ObservationIgnored var installError: @MainActor () -> ShellIntegrationError? = { nil }
    /// Puts a command at the active tab's prompt and focuses it (set by the workspace).
    @ObservationIgnored var onInsert: (@MainActor (String) -> Void)?
    /// Gives the keyboard back to the view that had it before the card's field took it (set by the field).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?
    /// The clock and calendar of the rows' relative times ("2 min ago"); fixed in tests and renders.
    @ObservationIgnored var now: @MainActor () -> Date = { Date() }
    @ObservationIgnored var calendar = Calendar.current
    /// The latest read, remove or clear (awaited by tests).
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?

    init(store: (any CommandHistoryStore)?, project: URL, settings: any SettingsStore) {
        self.store = store
        self.project = project
        self.settings = settings
    }

    var selectedRow: CommandHistoryEntry? {
        rows.indices.contains(selectedIndex) ? rows[selectedIndex] : nil
    }

    /// What replaces the list: an error, the project's empty state (or the note explaining it), or "no match".
    var message: CommandHistoryMessage? {
        if let loadError {
            return .error(loadError.localizedDescription)
        }
        guard isLoaded else {
            return nil
        }
        if entries.isEmpty {
            return notice.map(CommandHistoryMessage.notice) ?? .empty
        }
        return rows.isEmpty ? .noMatches : nil
    }

    /// The footer offers Clear History… only with commands to clear and no error, whose message already offers it
    /// (UX2-07, UX2-08).
    var footerOffersClear: Bool {
        loadError == nil && !entries.isEmpty
    }

    /// The note shown over the list (when the list or "no match" is shown).
    var listNotice: CommandHistoryNotice? {
        entries.isEmpty || loadError != nil ? nil : notice
    }

    /// Opens the card with an empty filter and reads the history.
    @discardableResult
    func present() -> Task<Void, Never> {
        query = ""
        isPresented = true
        refreshNotice()
        return reload()
    }

    /// Esc, a click outside, a confirmed row or another card.
    func dismiss() {
        guard isPresented else { return }
        isPresented = false
        restoreFocus?()
    }

    func moveSelection(by delta: Int) {
        guard !rows.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), rows.count - 1)
    }

    /// Return: the selected command goes to the terminal, never with a newline.
    func confirm() {
        guard let row = selectedRow else { return }
        confirm(row)
    }

    /// A click on `row`.
    func confirm(_ row: CommandHistoryEntry) {
        dismiss()
        onInsert?(row.command)
    }

    /// ⌘⌫: forgets the selected command. `false` without one (the field then deletes its text).
    func deleteToBeginningOfLine() -> Bool {
        guard let row = selectedRow else { return false }
        entries.removeAll { $0.command == row.command }
        applyFilter(keepingSelection: true)
        guard let store else { return true }
        let project = project
        lastTask = Task { [weak self] in
            do {
                try await store.remove(command: row.command, project: project)
            } catch {
                self?.failureMessage = error.localizedDescription
                self?.reload()
            }
        }
        return true
    }

    /// Reads the history again (after a recorded command while the card is shown, or when it opens).
    @discardableResult
    func reload() -> Task<Void, Never> {
        guard let store else {
            show([], error: nil)
            return Task {}
        }
        let project = project
        let task = Task { [weak self] in
            do {
                let entries = try await store.entries(project: project)
                self?.show(entries, error: nil)
            } catch let error as CommandHistoryError {
                self?.show([], error: error)
            } catch {
                self?.show([], error: .unreadable) // The protocol throws only CommandHistoryError.
            }
        }
        lastTask = task
        return task
    }

    /// A command was recorded: a shown card lists it.
    func historyChanged() {
        if isPresented {
            reload()
        }
    }

    /// A session's shell integration status changed, or a setting did.
    func refreshNotice() {
        notice = CommandHistoryNotice.current(
            isRecordingOn: settings.value(for: AppSettings.terminalCommandHistory),
            isIntegrationOn: settings.value(for: AppSettings.terminalShellIntegration),
            installError: installError(),
            activeStatus: activeStatus()
        )
    }

    // MARK: Clear

    /// Clear History… (the card's footer, the error state, File > Clear Command History…): asks first.
    func requestClear() {
        isConfirmingClear = true
    }

    func cancelClear() {
        isConfirmingClear = false
    }

    /// The confirmation's destructive button: forgets every command of the project.
    @discardableResult
    func confirmClear() -> Task<Void, Never> {
        isConfirmingClear = false
        guard let store else { return Task {} }
        let project = project
        let task = Task { [weak self] in
            do {
                try await store.clear(project: project)
                self?.show([], error: nil)
            } catch {
                self?.failureMessage = error.localizedDescription
            }
        }
        lastTask = task
        return task
    }

    func dismissFailure() {
        failureMessage = nil
    }

    // MARK: Private

    private func show(_ newEntries: [CommandHistoryEntry], error: CommandHistoryError?) {
        entries = newEntries
        loadError = error
        isLoaded = true
        applyFilter()
    }

    private func applyFilter(keepingSelection: Bool = false) {
        rows = CommandHistoryFilter.entries(entries, matching: query)
        selectedIndex = keepingSelection ? min(selectedIndex, max(rows.count - 1, 0)) : 0
    }
}
