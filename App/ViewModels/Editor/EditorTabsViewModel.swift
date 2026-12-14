import CoreKit
import EditorKit
import Foundation
import Observation
import os

/// The editor tabs of one workspace window: the open files in strip order and the active one.
///
/// Selecting a file (tree or Changes list) opens it with `openFromSelection(_:)`: in a permanent tab by default, or
/// in the preview tab when Settings › General › "Use preview tab" is on (`AppSettings.editorUsesPreviewTab`, read at
/// each open), which the next selection replaces unless it was edited or kept open; an already open file is only
/// activated. Activating a tab loads a tab
/// restored at launch, or checks a loaded one against the disk, shows its Get Info in the header and moves the
/// workspace selection to it (`onActivate`). A folder selection shows its Get Info with no active tab. Closing,
/// restore and file events live in the extensions. Every change of the tab set, order, preview flags or active tab
/// is written to Settings (`persist()`).
@MainActor
@Observable
final class EditorTabsViewModel {
    /// How a file is opened from a selection.
    enum OpenMode: Sendable, Equatable {
        /// Single click with "Use preview tab" on: the preview tab (replaced by the next selection).
        case preview
        /// Double click, or a single click with "Use preview tab" off (the default): a permanent tab (an open preview
        /// of the same file is pinned).
        case permanent
    }

    /// The open tabs, in strip order (both panes' tabs in one order); changed only by this type and its extensions.
    var tabs: [EditorTab] = []
    /// The tab shown in the main area; `nil` while a folder's Get Info (or the project summary) is shown. Every new
    /// active tab is noted in `activationOrder` (Recent Files). With two panes, the focused pane's active tab; changed
    /// only by this type and its extensions.
    var activeTabID: UUID? {
        didSet {
            if let activeTabID, activeTabID != oldValue {
                noteActivation(of: activeTabID)
                panes.activated(activeTabID, previous: oldValue)
            }
            showVisibleTabs()
            if activeTabID != oldValue {
                onActiveTabChange?(activeTab)
            }
        }
    }

    /// The split into two panes (SPLIT, `+Panes`): each tab's pane, the focused pane, the other pane's active tab.
    var panes = EditorPaneLayout() {
        didSet {
            if panes.otherActiveTabID != oldValue.otherActiveTabID {
                showVisibleTabs()
                let shown = panes.otherActiveTabID.flatMap(tab(withID:))
                loadIfNeeded(shown)
                onOtherPaneTabChange?(shown)
            }
        }
    }

    /// Unified or split, for every diff tab of every window: the shared editor options' (`AppSettings.diffViewStyle`),
    /// so a change in one window reaches the others at once (AUDIT3 DF4).
    var diffViewStyle: DiffViewStyle {
        get { appearance.editor.diffViewStyle }
        set { appearance.editor.diffViewStyle = newValue }
    }

    /// The tab whose editor last reported keyboard focus (`updateEditorFocus(tabID:isFocused:)`, from EditorKit's
    /// focus callback); `nil` once it reported losing it.
    var focusedEditorTabID: UUID?

    /// Grows with each request that the active terminal tab take the keyboard (`+Terminals`); the main area of the pane
    /// it names answers.
    var terminalFocusRequest = EditorTerminalFocusRequest()
    /// The active tab changed (set by `WorkspaceViewModel`: the terminal panel learns which terminal is shown).
    @ObservationIgnored var onActiveTabChange: (@MainActor (EditorTab?) -> Void)?
    /// The unfocused pane's shown tab changed (set by `WorkspaceViewModel`: that terminal is in view for the bell).
    @ObservationIgnored var onOtherPaneTabChange: (@MainActor (EditorTab?) -> Void)?
    /// Asks to close a terminal tab's terminal like the panel does (asks first when busy); returns whether it closed.
    @ObservationIgnored var onCloseTerminal: (@MainActor (UUID) async -> Bool)?
    /// The active terminal tab was asked to take the keyboard (set by `WorkspaceViewModel`: it claims the keyboard).
    @ObservationIgnored var onTerminalFocusRequest: (@MainActor (UUID) -> Void)?
    /// A file tab the user closed, for Reopen Closed Tab (`+Reopen`).
    @ObservationIgnored var onClosedForReopen: (@MainActor (ClosedTab) -> Void)?
    /// Moves the workspace selection to an activated tab's file (set by `WorkspaceViewModel`; it does not reopen).
    @ObservationIgnored var onActivate: (@MainActor (URL) -> Void)?
    /// A diff tab was activated: the Changes list selects its row (set by `WorkspaceViewModel`).
    @ObservationIgnored var onActivateDiff: (@MainActor (DiffTabKey) -> Void)?
    /// Runs a diff header's chip (set by `WorkspaceViewModel`).
    @ObservationIgnored var onDiffChip: (@MainActor (DiffChipAction, GitRepositoryPath) -> Void)?
    /// Runs a diff tab's hunk action (set by `WorkspaceViewModel`).
    @ObservationIgnored var onDiffHunk: (@MainActor (GitHunkAction, GitHunkSelection, String) -> Void)?
    /// Builds diff tabs' loaders; `nil` until git is available (set by `WorkspaceViewModel`).
    @ObservationIgnored var diffService: (any GitDiffProviding)?
    /// Waits for git and returns its diff service (set by `WorkspaceViewModel`); restore asks for it only when diff tabs
    /// were remembered and `diffService` is not set yet (DIFFRESTORE).
    @ObservationIgnored var resolveDiffService: (@MainActor () async -> (any GitDiffProviding)?)?
    /// The workspace selection (set by `WorkspaceViewModel`): Get Info after the last tab closed.
    @ObservationIgnored var currentSelection: (@MainActor () -> URL?)?

    @ObservationIgnored let project: URL
    @ObservationIgnored let service: any TextFileServicing
    @ObservationIgnored let previews: EditorPreviewServices
    /// Opens a file linked from a Markdown preview in this window (set by `WorkspaceViewModel`).
    @ObservationIgnored var onOpenLinkedFile: (@MainActor (URL) -> Void)?
    @ObservationIgnored let settings: any SettingsStore
    /// The shared code font settings every editor of this workspace reads its font from.
    @ObservationIgnored let appearance: AppearanceSettingsViewModel
    @ObservationIgnored let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let detail: FileDetailViewModel
    @ObservationIgnored let prompter: UnsavedChangesPrompter
    /// Incremented per open and activation, so a slow load for an older selection never takes over the main area.
    @ObservationIgnored private var generation = 0
    /// The one run of `restore()` (once per workspace, not on every window reappearance); a later caller awaits it.
    @ObservationIgnored var restoreTask: Task<Void, Never>?
    /// Restored file tabs that wait for the restored terminals to fill the primary pane (`+PaneRestore`).
    @ObservationIgnored var pendingSecondaryTabIDs: Set<UUID> = []
    /// The restored tab the pane without the keyboard showed before the quit, until the restore placed it (F3).
    @ObservationIgnored var rememberedOtherTabID: UUID?
    /// The open tabs' IDs, most recently activated first (`EditorTabsViewModel+Recent`); in memory only.
    @ObservationIgnored var activationOrder: [UUID] = []

    init(
        project: URL,
        service: any TextFileServicing,
        previews: EditorPreviewServices,
        settings: any SettingsStore,
        appearance: AppearanceSettingsViewModel,
        detail: FileDetailViewModel,
        prompter: UnsavedChangesPrompter,
        errors: WorkspaceErrorReporter,
        logger: Logger
    ) {
        self.project = project
        self.service = service
        self.previews = previews
        self.settings = settings
        self.appearance = appearance
        self.detail = detail
        self.prompter = prompter
        self.errors = errors
        self.logger = logger
    }

    var activeTab: EditorTab? {
        tabs.first { $0.id == activeTabID }
    }

    /// The active file tab's editor (Save, find, the header); `nil` on a diff tab.
    var activeEditor: EditorViewModel? {
        activeTab.flatMap { $0.isFile ? $0.editor : nil }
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
        guard editor.document != nil || editor.notice != nil || editor.image != nil else {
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
        if tab.terminal == nil, tab.imageViewer == nil {
            onActivate?(tab.url) // A terminal (or its image viewer) is no file: the tree keeps its selection.
        }
        if let diff = tab.diff {
            onActivateDiff?(diff.key)
        }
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

    // MARK: Internal (shared with the extensions)

    var activeIndex: Int? {
        tabs.firstIndex { $0.id == activeTabID }
    }

    func makeEditor() -> EditorViewModel {
        EditorViewModel(
            service: service, images: previews.images, appearance: appearance, errors: errors,
            logger: logger, clipboardName: previews.clipboardName
        )
    }

    /// Adds restored or opened tabs; tracks their pin-by-edit so it is persisted.
    func adopt(_ tab: EditorTab) {
        tab.onPinnedByEdit = { [weak self] in
            self?.persist()
        }
    }

    /// Adds tabs at the end of the focused pane without activating them (restore, terminals moved in).
    func append(_ newTabs: [EditorTab]) {
        let pane = panes.focusedPane
        let position = panes.orderIndex(forSlot: Int.max, in: pane, order: tabs.map(\.id), moving: nil)
        tabs.insert(contentsOf: newTabs, at: position)
        newTabs.forEach { panes.assign($0.id, to: pane) }
    }

    /// Puts the strip in `order`, the same tabs (`+Reorder`).
    func setOrder(_ order: [EditorTab]) {
        tabs = order
    }

    /// Shows `url`'s Get Info (or the project summary for `nil`) with no active tab.
    func showWithoutTab(_ url: URL?) async {
        if activeTabID != nil {
            activeTabID = nil
            persist()
        }
        await detail.show(url)
    }

    // MARK: Private

    /// Adds `tab` to the focused pane: in place of that pane's clean preview tab (one preview per pane), else after its
    /// active tab, else after its last tab.
    func insert(_ tab: EditorTab) {
        adopt(tab)
        let pane = panes.focusedPane
        if tab.isPreview, let index = replaceablePreviewIndex(in: pane) {
            tabs[index].diff?.cancel()
            tabs[index] = tab
            panes.assign(tab.id, to: pane)
            return
        }
        let order = tabs.map(\.id)
        let position = activeIndex.map { $0 + 1 }
            ?? panes.orderIndex(forSlot: Int.max, in: pane, order: order, moving: nil)
        tabs.insert(tab, at: position)
        panes.assign(tab.id, to: pane)
    }

    /// The index of `pane`'s preview tab when it may be replaced. A preview edited without the pin being observed yet
    /// is pinned here, so a pane never has more than one preview tab and edited text is never dropped.
    private func replaceablePreviewIndex(in pane: EditorPane) -> Int? {
        guard let index = tabs.firstIndex(where: { $0.isPreview && panes.pane(of: $0.id) == pane }) else {
            return nil
        }
        let preview = tabs[index]
        guard !preview.isDirty, !preview.hasBeenEdited else {
            preview.pin()
            return nil
        }
        return index
    }
}
