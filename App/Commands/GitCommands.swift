import SwiftUI

/// The Git menu (git spec §1): Branches… for the key project window, with the current keymap's key. Later rounds add
/// their items here. It acts on `\.workspace`, so it is disabled while the Welcome window (or no window) is key, and in
/// a folder that is not a repository. As a menu key equivalent ⌃⇧` is handled by the main menu before the focused view,
/// so the terminal never receives it.
struct GitCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandMenu(Text("git.menu.title", tableName: "Git")) {
            Button {
                workspace?.toggleBranches()
            } label: {
                Text("git.branch.open", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .branches))
            .disabled(workspace?.branchPopup.isAvailable != true)
        }
    }
}
