import SwiftUI

/// The Git menu (git spec §1, §4): Branches… for the key project window, then Stage All, Unstage All and Discard
/// Changes… for the Changes list. Round 3 adds Commit…. Branches… acts on `\.workspace`, so it is disabled while the
/// Welcome window (or no window) is key, and in a folder that is not a repository. As a menu key equivalent ⌃⇧` is
/// handled by the main menu before the focused view, so the terminal never receives it.
///
/// The Changes items act on `\.gitChanges`, published only while the Changes list has focus: elsewhere they are
/// disabled
/// and a disabled item's key equivalent goes on to the focused view, so ⌥⌘S and ⌥⌘U stage nothing from the terminal or
/// the editor. Discard Changes… only asks: the card does the discarding.
struct GitCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?
    @FocusedValue(\.gitChanges) private var changes: GitChangesViewModel?

    var body: some Commands {
        CommandMenu(Text("git.menu.title", tableName: "Git")) {
            Button {
                workspace?.toggleBranches()
            } label: {
                Text("git.branch.open", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .branches))
            .disabled(workspace?.branchPopup.isAvailable != true)
            Divider()
            Button {
                changes?.stageAll()
            } label: {
                Text("git.menu.stageAll", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .stageAll))
            .disabled(changes?.canStageAll != true)
            Button {
                changes?.unstageAll()
            } label: {
                Text("git.menu.unstageAll", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .unstageAll))
            .disabled(changes?.canUnstageAll != true)
            Button {
                changes?.requestDiscardOfSelection()
            } label: {
                Text("git.menu.discard", tableName: "Git")
            }
            .disabled(changes?.canDiscardSelection != true)
        }
    }
}
