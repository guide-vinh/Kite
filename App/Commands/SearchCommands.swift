import SwiftUI

/// File > Open Quickly… (Go to File: ⇧⌘O in JetBrains, ⌘P in Kite classic) and File > Find Action… (⇧⌘A / ⇧⌘P), which
/// open Search Everywhere on its Files / Actions tab, File > Recent Files… (⌘E in JetBrains, unbound in Kite classic)
/// and Edit > Find in Files… (⇧⌘F, opens the Find in Files popup) for the key project window; the keys come from the
/// current keymap. Recent Files is enabled in any project window, so its key works from the terminal too.
///
/// Placement: SwiftUI's File menu has Page Setup… and Print… (⌘P) in the `.printItem` group. Kite prints nothing, so
/// that group is replaced by Open Quickly…, and exactly one ⌘P item exists (`SearchMenuTests`). Find in Files… goes
/// after the text-editing group, next to Find… (⌘F, `EditorCommands`). Both items act on `\.workspace`, published
/// only by project windows, so they are disabled while the Welcome window (or no window) is key. As menu key
/// equivalents they are handled by the main menu before the focused view's `keyDown`, so ⌘P / ⇧⌘F typed in the
/// terminal never reach the shell (see `ShortcutRegistry`).
struct SearchCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    /// The titles of the items that open Search Everywhere: its Actions tab does not list them
    /// (`MainMenuActionProvider`). SwiftUI's menu items carry no identifier of ours, so they are known by title.
    static func searchEverywhereItemTitles(bundle: Bundle = .main) -> Set<String> {
        [
            String(localized: "search.menu.openQuickly", table: "Search", bundle: bundle),
            String(localized: "search.menu.findAction", table: "Search", bundle: bundle),
        ]
    }

    var body: some Commands {
        CommandGroup(replacing: .printItem) {
            Button {
                workspace?.showSearchEverywhere(.files)
            } label: {
                Text("search.menu.openQuickly", tableName: "Search")
            }
            .keyboardShortcut(keymap.shortcut(for: .quickOpen))
            .disabled(workspace == nil)
            Button {
                workspace?.showRecentFiles()
            } label: {
                Text("search.menu.recentFiles", tableName: "Search")
            }
            .keyboardShortcut(keymap.shortcut(for: .recentFiles))
            .disabled(workspace == nil)
            Button {
                workspace?.showSearchEverywhere(.actions)
            } label: {
                Text("search.menu.findAction", tableName: "Search")
            }
            .keyboardShortcut(keymap.shortcut(for: .findAction))
            .disabled(workspace == nil)
        }
        CommandGroup(after: .textEditing) {
            Button {
                workspace?.showFindInFiles()
            } label: {
                Text("search.menu.findInFiles", tableName: "Search")
            }
            .keyboardShortcut(keymap.shortcut(for: .findInFiles))
            .disabled(workspace == nil)
        }
    }
}
