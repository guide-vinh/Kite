/// Which part of a project's views last had the keyboard (UX1-02): kept per workspace while another project of the
/// same window is shown, and given the keyboard back when the project is shown again.
enum WorkspaceFocusOwner: Sendable, Equatable {
    /// The active editor tab's text (or diff) view.
    case editor
    /// A tool window: the file tree, the Changes list or the terminal.
    case toolWindow(ToolWindow)
    /// The commit message field (in the Changes tool window).
    case commitField

    /// Where the keyboard goes when the project is shown again.
    enum Restore: Sendable, Equatable {
        /// The active editor tab takes it.
        case editor
        /// The tool window (Files, Changes or the terminal) takes it.
        case toolWindow(ToolWindow)
        /// The commit message field takes it.
        case commitField
        /// The owner is gone (its tab closed, its tool window hidden), or nothing had the keyboard:
        /// `ToolWindowsViewModel.focusFallback()`.
        case fallback

        /// Whether the terminal must not take the keyboard on its own while this restore runs: only the terminal's
        /// own restore lets it.
        var blocksTerminalSelfFocus: Bool {
            self != .toolWindow(.terminal)
        }
    }

    /// The owner from the views' focus reports, the commit field first (it sits inside the Changes tool window);
    /// `nil` when none of them has the keyboard.
    static func current(
        commitField: Bool,
        editor: Bool,
        toolWindow: ToolWindow?
    ) -> WorkspaceFocusOwner? {
        if commitField {
            return .commitField
        }
        if editor {
            return .editor
        }
        return toolWindow.map(WorkspaceFocusOwner.toolWindow)
    }

    /// The restore for `owner` (`nil`: nothing had the keyboard), given what is there now: an editor tab, and which
    /// tool windows are shown.
    static func restore(
        for owner: WorkspaceFocusOwner?,
        hasEditorTab: Bool,
        isVisible: (ToolWindow) -> Bool
    ) -> Restore {
        switch owner {
        case nil:
            .fallback
        case .editor:
            hasEditorTab ? .editor : .fallback
        case let .toolWindow(toolWindow):
            isVisible(toolWindow) ? .toolWindow(toolWindow) : .fallback
        case .commitField:
            isVisible(.changes) ? .commitField : .fallback
        }
    }
}
