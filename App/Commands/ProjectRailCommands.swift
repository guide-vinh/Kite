import SwiftUI

/// Window menu: Go to Project 1…9 (⌥⌘1…⌥⌘9 in both presets, read from the current keymap), in rail order, 9 being
/// the last project. Each item is titled with its project's name, or "Project N" (disabled) when there is no such
/// project; all are disabled outside a project window. ⌘` stays the system's window cycling.
///
/// View menu: "Expand Project Rail" / "Collapse Project Rail" (title follows the state; no keyboard shortcut, spec §4),
/// disabled outside a project window.
struct ProjectRailCommands: Commands {
    private static let table = "ProjectRail"

    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset rebuilds the items).
    let keymap: Keymap
    let rail: ProjectRailViewModel
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Button {
                rail.toggleExpanded()
            } label: {
                Text(expandTitleKey, tableName: Self.table)
            }
            .disabled(workspace == nil)
        }
        CommandGroup(after: .windowArrangement) {
            Divider()
            ForEach(ProjectShortcutSlot.all, id: \.self) { slot in
                item(slot: slot)
            }
        }
    }

    private var expandTitleKey: LocalizedStringKey {
        rail.isExpanded ? "projectRail.command.collapse" : "projectRail.command.expand"
    }

    @ViewBuilder private func item(slot: Int) -> some View {
        if let action = ShortcutAction.goToProject(slot: slot) {
            let target = rail.projectURL(forShortcutIndex: slot)
            Button {
                if let current = workspace?.project.url {
                    rail.goToProject(atShortcutIndex: slot, from: current)
                }
            } label: {
                title(slot: slot, target: target)
            }
            .keyboardShortcut(keymap.shortcut(for: action))
            .disabled(target == nil || workspace == nil)
        }
    }

    private func title(slot: Int, target: URL?) -> Text {
        guard let target else {
            return Text(String(
                localized: "projectRail.command.emptySlot", defaultValue: "Project \(slot)", table: Self.table
            ))
        }
        return Text(verbatim: target.lastPathComponent)
    }
}
