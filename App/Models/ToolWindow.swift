import Foundation

/// Kite's tool windows (IntelliJ's term): the sidebar's three segments and the bottom terminal panel. Each has a
/// keymap action that shows and focuses it, or hides it when it already has focus (`ToolWindowsViewModel.toggle`).
///
/// The three sidebar tool windows are segments of one column (one is shown at a time, sharing the sidebar width);
/// the terminal is the bottom panel. Search (⌘3) is not a tool window any more: it opens the Find in Files popup
/// (`ToolWindowCommands`, step 25 round C2).
enum ToolWindow: Sendable, Hashable, CaseIterable {
    case files
    case changes
    /// The Run segment: the project's tasks and the last run's problems (step 47).
    case run
    /// The Sessions segment: every agent tab of every open project (G3, form A prototype).
    case sessions
    case terminal

    /// The tool window of a sidebar segment.
    init(sidebarTab: SidebarTab) {
        switch sidebarTab {
        case .files: self = .files
        case .changes: self = .changes
        case .run: self = .run
        case .sessions: self = .sessions
        }
    }

    /// The sidebar segment it is; `nil` for the terminal (the bottom panel).
    var sidebarTab: SidebarTab? {
        switch self {
        case .files: .files
        case .changes: .changes
        case .run: .run
        case .sessions: .sessions
        case .terminal: nil
        }
    }

    /// The keymap action that toggles it (View > Tool Windows).
    var shortcutAction: ShortcutAction {
        switch self {
        case .files: .showFilesToolWindow
        case .changes: .showChangesToolWindow
        case .run: .showRunToolWindow
        case .sessions: .showSessionsToolWindow
        case .terminal: .showTerminalToolWindow
        }
    }

    /// The name in View > Tool Windows.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .files:
            String(localized: "toolWindow.files", table: "Workspace", bundle: bundle, locale: locale)
        case .changes:
            String(localized: "toolWindow.changes", table: "Workspace", bundle: bundle, locale: locale)
        case .run:
            String(localized: "toolWindow.run", table: "Workspace", bundle: bundle, locale: locale)
        case .sessions:
            String(localized: "toolWindow.sessions", table: "Workspace", bundle: bundle, locale: locale)
        case .terminal:
            String(localized: "toolWindow.terminal", table: "Workspace", bundle: bundle, locale: locale)
        }
    }
}
