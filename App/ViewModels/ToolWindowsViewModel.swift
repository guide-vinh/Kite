import CoreKit
import Foundation
import Observation

/// The tool windows of one project window (`ToolWindow`): which are shown, which has keyboard focus, and the
/// IntelliJ-style toggle of their keys.
///
/// - A tool window's key (`toggle(_:)`) shows and focuses it; pressed while it has focus, it hides it and gives the
///   keyboard to `focusFallback()` (the editor, else the terminal, else the shown sidebar tool window); pressed while
///   it is shown but not focused, it only focuses it.
/// - Esc in Files or Changes (`returnFocusToEditor()`) gives the keyboard to `focusFallback()` too.
/// - The sidebar tool windows are segments of one column: showing one selects its segment and shows the column;
///   hiding the shown one hides the column. The terminal is the bottom panel.
///
/// Shown / hidden state is read from the settings store when the window opens and written on every change
/// (`AppSettings.sidebarVisible`, `.sidebarToolWindow`, `.terminalVisible`). Focus moves through requests the views
/// take (`focusRequest(for:)`, `takeFocusRequest(for:)`) and reports they send (`updateFocus(_:isFocused:)`); the
/// terminal's and the editor's focus come from closures the workspace sets.
///
/// Maximize Terminal (`ToolWindowsViewModel+Maximize`) hides everything but the terminal and keeps the layout it
/// replaced in `maximizeSnapshot`; while maximized, showing a sidebar tool window or a tool window key restores that
/// layout first. Maximizing and restoring write none of the shown / hidden keys.
@MainActor
@Observable
final class ToolWindowsViewModel {
    private(set) var isSidebarVisible: Bool
    /// The sidebar segment shown while the column is visible (kept while it is hidden).
    private(set) var sidebarTab: SidebarTab
    private(set) var isTerminalVisible: Bool
    /// The sidebar tool window whose list or field last reported keyboard focus.
    private(set) var focusedSidebarToolWindow: ToolWindow?
    /// Focus requests per tool window: a view focuses itself when its count grows (`takeFocusRequest(for:)`). One
    /// observed property per tool window, so a request for one (the terminal's, on every project switch) does not
    /// invalidate the views that read another's (the sidebar, whose file tree list re-diffs every row; KX-01).
    private(set) var filesFocusRequests = 0
    private(set) var changesFocusRequests = 0
    private(set) var runFocusRequests = 0
    private(set) var terminalFocusRequests = 0
    /// The layout Maximize Terminal replaced; `nil` while the terminal is not maximized.
    private(set) var maximizeSnapshot: TerminalMaximizeSnapshot?
    /// Whether the editor area was maximized when the project closed (`AppSettings.editorMaximizedProjects`), until
    /// the restored terminals settle (`applyRememberedEditorMaximize(hasTerminalTab:)`).
    @ObservationIgnored var pendingEditorMaximize = false
    /// Called with the maximized pane (`nil`: none) whenever it changes (the bell's "in view" reads whether the editor
    /// area is on screen, ADR 2026-12-05 reveal-the-host-container).
    @ObservationIgnored var onMaximizedPaneChange: (@MainActor (MaximizedPane?) -> Void)?

    /// Whether the terminal panel has keyboard focus (the workspace's terminal tabs).
    @ObservationIgnored var isTerminalFocused: @MainActor () -> Bool = { false }
    /// Gives the active editor tab keyboard focus; `false` without an editor tab (nothing to focus).
    @ObservationIgnored var focusEditor: @MainActor () -> Bool = { false }

    @ObservationIgnored private var takenFocusRequests: [ToolWindow: Int] = [:]
    @ObservationIgnored let store: any SettingsStore
    /// The window's project (canonical, `Project.url`): its entry in `AppSettings.terminalMaximizedProjects` or
    /// `.editorMaximizedProjects`.
    @ObservationIgnored let projectURL: URL?

    init(store: any SettingsStore, projectURL: URL? = nil) {
        self.store = store
        self.projectURL = projectURL
        isSidebarVisible = store.value(for: AppSettings.sidebarVisible)
        sidebarTab = store.value(for: AppSettings.sidebarToolWindow)
        isTerminalVisible = store.value(for: AppSettings.terminalVisible)
        openMaximizedIfRemembered()
    }

    /// Whether Maximize Terminal is on in this window.
    var isTerminalMaximized: Bool {
        maximizeSnapshot?.pane == .terminal
    }

    /// Whether the editor area is maximized in this window (its active tab a terminal, `+EditorMaximize`).
    var isEditorMaximized: Bool {
        maximizeSnapshot?.pane == .editor
    }

    /// Whether a pane is maximized (the terminal panel or the editor area).
    var isMaximized: Bool {
        maximizeSnapshot != nil
    }

    func isVisible(_ toolWindow: ToolWindow) -> Bool {
        guard let tab = toolWindow.sidebarTab else {
            return isTerminalVisible
        }
        return isSidebarVisible && sidebarTab == tab
    }

    /// The shown tool window that has keyboard focus, if any.
    var focusedToolWindow: ToolWindow? {
        if isTerminalVisible, isTerminalFocused() {
            return .terminal
        }
        guard let sidebar = focusedSidebarToolWindow, isVisible(sidebar) else {
            return nil
        }
        return sidebar
    }

    /// The tool window's key (View > Tool Windows): hidden → show and focus; shown → focus; focused → hide, and the
    /// keyboard goes to `focusFallback()` (so with no editor tab it is not left with nobody, UX1-03).
    func toggle(_ toolWindow: ToolWindow) {
        guard !isMaximized else {
            toggleWhileMaximized(toolWindow)
            return
        }
        guard isVisible(toolWindow) else {
            show(toolWindow)
            requestFocus(toolWindow)
            return
        }
        guard focusedToolWindow == toolWindow else {
            requestFocus(toolWindow)
            return
        }
        hide(toolWindow)
        focusFallback()
    }

    /// Shows the tool window without moving focus (a segment click). While maximized a sidebar tool window restores
    /// the layout first; the terminal is shown already.
    func show(_ toolWindow: ToolWindow) {
        if isEditorMaximized || (isTerminalMaximized && toolWindow.sidebarTab != nil) {
            restoreLayout(restoringFocus: false)
        }
        guard let tab = toolWindow.sidebarTab else {
            setTerminalVisible(true)
            return
        }
        if sidebarTab != tab {
            sidebarTab = tab
            store.set(tab, for: AppSettings.sidebarToolWindow)
        }
        setSidebarVisible(true)
    }

    /// Shows the tool window and focuses it, whatever had focus (a new terminal tab).
    func showAndFocus(_ toolWindow: ToolWindow) {
        show(toolWindow)
        requestFocus(toolWindow)
    }

    /// Hides the tool window; a hidden one stays hidden, and a sidebar tool window that is not the shown segment
    /// changes nothing.
    func hide(_ toolWindow: ToolWindow) {
        if isMaximized {
            restoreLayout(restoringFocus: false) // Hide from the layout the user sees after restoring.
        }
        guard isVisible(toolWindow) else {
            return
        }
        if toolWindow.sidebarTab == nil {
            setTerminalVisible(false)
        } else {
            setSidebarVisible(false)
        }
    }

    /// Esc in Files or Changes: the keyboard goes to `focusFallback()`, the editor when it has a tab, else the
    /// terminal, else the shown sidebar tool window. Returns `false` (the key is not used) only when nothing could
    /// take it.
    @discardableResult
    func returnFocusToEditor() -> Bool {
        focusFallback() != nil
    }

    /// A sidebar tool window's list or field gained (`true`) or lost (`false`) keyboard focus. The terminal's focus
    /// comes from `isTerminalFocused`.
    func updateFocus(_ toolWindow: ToolWindow, isFocused: Bool) {
        if isFocused {
            focusedSidebarToolWindow = toolWindow
        } else if focusedSidebarToolWindow == toolWindow {
            focusedSidebarToolWindow = nil
        }
    }

    /// Asks the tool window's view to take keyboard focus (now, or once it is on screen).
    func requestFocus(_ toolWindow: ToolWindow) {
        switch toolWindow {
        case .files: filesFocusRequests += 1
        case .changes: changesFocusRequests += 1
        case .run: runFocusRequests += 1
        case .terminal: terminalFocusRequests += 1
        }
    }

    /// The number of focus requests of the tool window (views use it as a task identity). Reads only that tool
    /// window's count.
    func focusRequest(for toolWindow: ToolWindow) -> Int {
        switch toolWindow {
        case .files: filesFocusRequests
        case .changes: changesFocusRequests
        case .run: runFocusRequests
        case .terminal: terminalFocusRequests
        }
    }

    /// Every tool window's focus request count (reads all of them).
    var focusRequests: [ToolWindow: Int] {
        Dictionary(uniqueKeysWithValues: ToolWindow.allCases.map { ($0, focusRequest(for: $0)) })
    }

    /// Called by the tool window's view: `true` once per new request, so a view that appears again (a segment
    /// switched back) does not take focus for an old request.
    func takeFocusRequest(for toolWindow: ToolWindow) -> Bool {
        let requested = focusRequest(for: toolWindow)
        guard requested > takenFocusRequests[toolWindow] ?? 0 else {
            return false
        }
        takenFocusRequests[toolWindow] = requested
        return true
    }

    /// Maximize on: keeps `snapshot` and shows its pane alone (the terminal panel, or the editor area with the panel
    /// hidden), writing no setting.
    func enterMaximized(replacing snapshot: TerminalMaximizeSnapshot) {
        maximizeSnapshot = snapshot
        isSidebarVisible = false
        isTerminalVisible = snapshot.pane == .terminal
        onMaximizedPaneChange?(snapshot.pane)
    }

    /// Maximize Terminal off: puts the kept layout back, writing no setting (the keys were never changed by
    /// maximizing, and other windows may have written them since). Returns the snapshot, `nil` when not maximized.
    func leaveMaximized() -> TerminalMaximizeSnapshot? {
        guard let snapshot = maximizeSnapshot else {
            return nil
        }
        maximizeSnapshot = nil
        isSidebarVisible = snapshot.isSidebarVisible
        sidebarTab = snapshot.sidebarTab
        isTerminalVisible = snapshot.isTerminalVisible
        onMaximizedPaneChange?(nil)
        return snapshot
    }

    private func setSidebarVisible(_ visible: Bool) {
        guard isSidebarVisible != visible else {
            return
        }
        isSidebarVisible = visible
        store.set(visible, for: AppSettings.sidebarVisible)
    }

    private func setTerminalVisible(_ visible: Bool) {
        guard isTerminalVisible != visible else {
            return
        }
        isTerminalVisible = visible
        store.set(visible, for: AppSettings.terminalVisible)
    }
}
