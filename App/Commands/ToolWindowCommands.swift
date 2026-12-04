import SwiftUI

/// View > Tool Windows: Files, Changes, Search, Run and Terminal with the current keymap's keys (JetBrains ⌘1 / ⌘0 /
/// ⌘3 / ⌘4 / ⌥F12, Kite classic ⌘1 / ⌘2 / ⌘3 / ⌘4 / ⌃`). Files, Changes, Run (step 47) and Terminal carry a check mark
/// while shown; choosing one, or pressing its key, toggles it IntelliJ-style in the key project window
/// (`ToolWindowsViewModel.toggle`: show and focus, focus, or hide and focus the editor). Search is a plain item without
/// a check mark: it opens the Find in
/// Files popup (`WorkspaceViewModel.showFindInFiles`), like Edit > Find in Files… (⇧⌘F); it stays here, where
/// IntelliJ lists its ⌘3 Find tool window, so the key is found where JetBrains users look for it (step 25 round C2).
/// Every item is disabled without a key project window (`\.workspace`). As menu key equivalents the keys are handled
/// by the main menu before the focused view, so the terminal never receives them. JetBrains' second Changes key (⌘9)
/// is a hidden item next to Changes (`ChangesToolWindowAlias`, installed by the app delegate). After a divider,
/// Maximize Terminal (brief 42 A, JetBrains ⇧⌘', Kite classic ⇧⌘↩) is checked while the terminal is maximized.
///
/// Placement: the View menu after Bigger / Smaller / Actual Size (`ViewCommands`), before SwiftUI's toolbar group.
struct ToolWindowCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    /// The Search item's title (it opens the Find in Files popup).
    nonisolated static func searchTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "toolWindow.search", table: "Workspace", bundle: bundle, locale: locale)
    }

    /// The Maximize Terminal item's title (a check mark while maximized).
    nonisolated static func maximizeTerminalTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "toolWindow.maximizeTerminal", table: "Workspace", bundle: bundle, locale: locale)
    }

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Menu {
                toggle(.files)
                toggle(.changes)
                Button {
                    workspace?.showSearchToolWindow()
                } label: {
                    Text(verbatim: Self.searchTitle())
                }
                .keyboardShortcut(keymap.shortcut(for: .showSearchToolWindow))
                .disabled(workspace == nil)
                toggle(.run)
                toggle(.terminal)
                Divider()
                maximizeTerminal
            } label: {
                Text("menu.view.toolWindows", tableName: "Workspace")
            }
            Divider()
        }
    }

    /// Maximize Terminal: checked while the key window's terminal (the panel, or the editor area's terminal) is
    /// maximized; any change toggles it (`WorkspaceViewModel.toggleMaximizeForActingTerminal`).
    private var maximizeTerminal: some View {
        Toggle(isOn: Binding(
            get: { workspace?.toolWindows.isMaximized ?? false },
            set: { _ in workspace?.toggleMaximizeForActingTerminal() }
        )) {
            Text(verbatim: Self.maximizeTerminalTitle())
        }
        .keyboardShortcut(keymap.shortcut(for: .toggleMaximizeTerminal))
        .disabled(workspace == nil)
    }

    private func toggle(_ toolWindow: ToolWindow) -> some View {
        Toggle(isOn: isShown(toolWindow)) {
            Text(verbatim: toolWindow.title())
        }
        .keyboardShortcut(keymap.shortcut(for: toolWindow.shortcutAction))
        .disabled(workspace == nil)
    }

    /// Checked while shown; any change (a click or the key) toggles the tool window rather than setting the value.
    private func isShown(_ toolWindow: ToolWindow) -> Binding<Bool> {
        Binding(
            get: { workspace?.toolWindows.isVisible(toolWindow) ?? false },
            set: { _ in workspace?.toggleToolWindow(toolWindow) }
        )
    }
}
