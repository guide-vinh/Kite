import CoreKit
import Observation

/// The tool windows of one project window (`ToolWindow`): which are shown, which has keyboard focus, and the
/// IntelliJ-style toggle of their keys.
///
/// - A tool window's key (`toggle(_:)`) shows and focuses it; pressed while it has focus, it hides it and gives the
///   editor focus; pressed while it is shown but not focused, it only focuses it.
/// - Esc in Files, Changes or Search (`returnFocusToEditor()`) focuses the editor; with no editor tab it does nothing.
/// - The sidebar tool windows are segments of one column: showing one selects its segment and shows the column;
///   hiding the shown one hides the column. The terminal is the bottom panel.
///
/// Shown / hidden state is read from the settings store when the window opens and written on every change
/// (`AppSettings.sidebarVisible`, `.sidebarToolWindow`, `.terminalVisible`). Focus moves through requests the views
/// take (`focusRequest(for:)`, `takeFocusRequest(for:)`) and reports they send (`updateFocus(_:isFocused:)`); the
/// terminal's and the editor's focus come from closures the workspace sets.
@MainActor
@Observable
final class ToolWindowsViewModel {
    private(set) var isSidebarVisible: Bool
    /// The sidebar segment shown while the column is visible (kept while it is hidden).
    private(set) var sidebarTab: SidebarTab
    private(set) var isTerminalVisible: Bool
    /// The sidebar tool window whose list or field last reported keyboard focus.
    private(set) var focusedSidebarToolWindow: ToolWindow?
    /// Focus requests per tool window: a view focuses itself when its count grows (`takeFocusRequest(for:)`).
    private(set) var focusRequests: [ToolWindow: Int] = [:]

    /// Whether the terminal panel has keyboard focus (the workspace's terminal tabs).
    @ObservationIgnored var isTerminalFocused: @MainActor () -> Bool = { false }
    /// Gives the active editor tab keyboard focus; `false` without an editor tab (nothing to focus).
    @ObservationIgnored var focusEditor: @MainActor () -> Bool = { false }

    @ObservationIgnored private var takenFocusRequests: [ToolWindow: Int] = [:]
    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        isSidebarVisible = store.value(for: AppSettings.sidebarVisible)
        sidebarTab = store.value(for: AppSettings.sidebarToolWindow)
        isTerminalVisible = store.value(for: AppSettings.terminalVisible)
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

    /// The tool window's key (View > Tool Windows): hidden → show and focus; shown → focus; focused → hide and focus
    /// the editor.
    func toggle(_ toolWindow: ToolWindow) {
        guard isVisible(toolWindow) else {
            show(toolWindow)
            requestFocus(toolWindow)
            return
        }
        guard focusedToolWindow == toolWindow else {
            requestFocus(toolWindow)
            return
        }
        _ = focusEditor()
        hide(toolWindow)
    }

    /// Shows the tool window without moving focus (a segment click).
    func show(_ toolWindow: ToolWindow) {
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

    /// Shows the tool window and focuses it, whatever had focus (Find in Files, a new terminal tab).
    func showAndFocus(_ toolWindow: ToolWindow) {
        show(toolWindow)
        requestFocus(toolWindow)
    }

    /// Hides the tool window; a hidden one stays hidden, and a sidebar tool window that is not the shown segment
    /// changes nothing.
    func hide(_ toolWindow: ToolWindow) {
        guard isVisible(toolWindow) else {
            return
        }
        if toolWindow.sidebarTab == nil {
            setTerminalVisible(false)
        } else {
            setSidebarVisible(false)
        }
    }

    /// Esc in Files, Changes or Search: focuses the editor. Returns `false` (the key is not used) without an editor
    /// tab.
    @discardableResult
    func returnFocusToEditor() -> Bool {
        focusEditor()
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
        focusRequests[toolWindow, default: 0] += 1
    }

    /// The number of focus requests of the tool window (views use it as a task identity).
    func focusRequest(for toolWindow: ToolWindow) -> Int {
        focusRequests[toolWindow] ?? 0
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
