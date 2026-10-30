import CoreKit
import Foundation
import Observation
import os

/// The editor tabs of one workspace window: the open files in strip order and the active one.
///
/// Selecting a file (tree or Changes list) opens it in the preview tab (`open(_:mode:)`), which the next selection
/// replaces unless it was edited or kept open; an already open file is only activated. Activating a tab loads a tab
/// restored at launch, or checks a loaded one against the disk, shows its Get Info in the header and moves the
/// workspace selection to it (`onActivate`). A folder selection shows its Get Info with no active tab. Closing,
/// restore and file events live in the extensions. Every change of the tab set, order, preview flags or active tab
/// is written to Settings (`persist()`).
@MainActor
@Observable
final class EditorTabsViewModel {
    /// How a file is opened from a selection.
    enum OpenMode: Sendable, Equatable {
        /// Single click: the preview tab (replaced by the next selection).
        case preview
        /// Double click: a permanent tab (an open preview of the same file is pinned).
        case permanent
    }

    /// The open tabs, in strip order.
    private(set) var tabs: [EditorTab] = []
    /// The tab shown in the main area; `nil` while a folder's Get Info (or the project summary) is shown.
    private(set) var activeTabID: UUID?
    /// Whether an editor of this window has keyboard focus (set by the view layer; routes ⌘W to the active tab).
    var isEditorFocused = false

    /// Moves the workspace selection to an activated tab's file (set by `WorkspaceViewModel`; it does not reopen).
    @ObservationIgnored var onActivate: (@MainActor (URL) -> Void)?
    /// The workspace selection (set by `WorkspaceViewModel`): Get Info after the last tab closed.
    @ObservationIgnored var currentSelection: (@MainActor () -> URL?)?

    @ObservationIgnored let project: URL
    @ObservationIgnored let service: any TextFileServicing
    @ObservationIgnored let settings: any SettingsStore
    @ObservationIgnored let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let detail: FileDetailViewModel
    @ObservationIgnored let prompter: UnsavedChangesPrompter
    /// Incremented per open and activation, so a slow load for an older selection never takes over the main area.
    @ObservationIgnored private var generation = 0
    /// `restore()` ran (it runs once per workspace, not on every window reappearance).
    @ObservationIgnored var hasRestored = false

    init(
        project: URL,
        service: any TextFileServicing,
        settings: any SettingsStore,
        detail: FileDetailViewModel,
        prompter: UnsavedChangesPrompter,
        errors: WorkspaceErrorReporter,
        logger: Logger
    ) {
        self.project = project
        self.service = service
        self.settings = settings
        self.detail = detail
        self.prompter = prompter
        self.errors = errors
        self.logger = logger
    }

    var activeTab: EditorTab? {
        tabs.first { $0.id == activeTabID }
    }

    /// The active tab's editor (Save, find, the header).
    var activeEditor: EditorViewModel? {
        activeTab?.editor
    }

    /// Whether any tab has unsaved changes (the window's edited dot, close and quit questions).
    var isDirty: Bool {
        tabs.contains(where: \.isDirty)
    }

    func tab(withID id: UUID) -> EditorTab? {
        tabs.first { $0.id == id }
    }

    func tab(for url: URL) -> EditorTab? {
        tabs.first { $0.isShowing(url) }
    }

    /// Opens `url` in a tab (see the type comment). An open file is activated (`.permanent` pins it); a new file is
    /// loaded, then replaces the clean preview tab or is inserted after the active tab. A folder (or a file that
    /// could not be read) opens no tab: the main area shows its Get Info, or the project summary after an error.
    func open(_ url: URL, mode: OpenMode) async {
        if let existing = tab(for: url) {
            if mode == .permanent, existing.pin() {
                persist()
            }
            await activate(existing.id)
            return
        }
        generation += 1
        let current = generation
        let editor = makeEditor()
        let showsInfo = await editor.open(url)
        guard current == generation, tab(for: url) == nil else {
            return
        }
        guard editor.document != nil || editor.notice != nil else {
            await showWithoutTab(showsInfo ? url : nil)
            return
        }
        let tab = EditorTab(url: url, isPreview: mode == .preview, editor: editor, showsInfo: showsInfo)
        insert(tab)
        activeTabID = tab.id
        persist()
        await detail.show(showsInfo ? url : nil)
    }

    /// Shows tab `id`: moves the selection to its file, loads it on first activation or checks it against the disk,
    /// and shows its Get Info.
    func activate(_ id: UUID) async {
        guard let tab = tab(withID: id) else {
            return
        }
        generation += 1
        if activeTabID != id {
            activeTabID = id
            persist()
        }
        onActivate?(tab.url)
        let wasLoaded = tab.isLoaded
        let showsInfo = await tab.load()
        if wasLoaded {
            await tab.editor.checkDisk()
        }
        guard activeTabID == id else {
            return
        }
        await detail.show(showsInfo ? tab.url : nil)
    }

    /// Activates the tab after the active one (the first after the last; the first when none is active).
    func selectNextTab() async {
        await selectTab(offset: 1)
    }

    /// Activates the tab before the active one (the last before the first; the last when none is active).
    func selectPreviousTab() async {
        await selectTab(offset: -1)
    }

    /// Keep Open (tab menu) or a double click on the tab: the preview tab becomes permanent.
    func keepOpen(_ id: UUID) {
        if tab(withID: id)?.pin() == true {
            persist()
        }
    }

    /// The selection was cleared (e.g. its file was trashed): the tabs stay; without an active tab the project
    /// summary is shown.
    func selectionCleared() async {
        guard activeTab == nil else {
            return
        }
        await detail.show(nil)
    }

    // MARK: Internal (shared with the extensions)

    var activeIndex: Int? {
        tabs.firstIndex { $0.id == activeTabID }
    }

    func makeEditor() -> EditorViewModel {
        EditorViewModel(service: service, settings: settings, errors: errors, logger: logger)
    }

    /// Adds restored or opened tabs; tracks their pin-by-edit so it is persisted.
    func adopt(_ tab: EditorTab) {
        tab.onPinnedByEdit = { [weak self] in
            self?.persist()
        }
    }

    /// Adds tabs at the end of the strip without activating them (restore).
    func append(_ newTabs: [EditorTab]) {
        tabs.append(contentsOf: newTabs)
    }

    /// Shows `url`'s Get Info (or the project summary for `nil`) with no active tab.
    func showWithoutTab(_ url: URL?) async {
        if activeTabID != nil {
            activeTabID = nil
            persist()
        }
        await detail.show(url)
    }

    /// Removes `removed` from the strip. When the active tab is among them, the nearest remaining tab to its right
    /// (else its left) is activated; with none left the selection's Get Info (or the project summary) is shown.
    func remove(_ removed: [EditorTab]) async {
        let ids = Set(removed.map(\.id))
        guard !ids.isEmpty else {
            return
        }
        let successor = activeTabID.flatMap { ids.contains($0) ? successor(ofActiveExcluding: ids) : nil }
        let activeWasRemoved = activeTabID.map(ids.contains) ?? false
        tabs.removeAll { ids.contains($0.id) }
        if activeWasRemoved {
            activeTabID = nil
            if let successor {
                await activate(successor)
            } else {
                await detail.show(selectionShowingInfo(excluding: removed))
            }
        }
        persist()
    }

    // MARK: Private

    private func insert(_ tab: EditorTab) {
        adopt(tab)
        if tab.isPreview, let index = replaceablePreviewIndex() {
            tabs[index] = tab
            return
        }
        let position = activeIndex.map { $0 + 1 } ?? tabs.endIndex
        tabs.insert(tab, at: position)
    }

    /// The preview tab's index when it may be replaced. A preview edited without the pin being observed yet is
    /// pinned here, so there is never more than one preview tab and edited text is never dropped.
    private func replaceablePreviewIndex() -> Int? {
        guard let index = tabs.firstIndex(where: \.isPreview) else {
            return nil
        }
        let preview = tabs[index]
        guard !preview.isDirty, !preview.hasBeenEdited else {
            preview.pin()
            return nil
        }
        return index
    }

    private func selectTab(offset: Int) async {
        guard !tabs.isEmpty else {
            return
        }
        let current = activeIndex ?? (offset > 0 ? -1 : tabs.count)
        let next = ((current + offset) % tabs.count + tabs.count) % tabs.count
        await activate(tabs[next].id)
    }

    private func successor(ofActiveExcluding ids: Set<UUID>) -> UUID? {
        guard let index = activeIndex else {
            return nil
        }
        let right = tabs[(index + 1)...].first { !ids.contains($0.id) }
        let left = tabs[..<index].last { !ids.contains($0.id) }
        return (right ?? left)?.id
    }

    /// The workspace selection for Get Info after the last tab closed; not a closed tab's file whose Get Info did
    /// not apply (a missing file), which would only report a read error.
    private func selectionShowingInfo(excluding removed: [EditorTab]) -> URL? {
        guard let selection = currentSelection?() else {
            return nil
        }
        let closedWithoutInfo = removed.contains { $0.isShowing(selection) && $0.showsInfo != true }
        return closedWithoutInfo ? nil : selection
    }
}
