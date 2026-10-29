import SwiftUI

/// File menu: Open Folder… (⌘O) and Open Recent, replacing the default New items.
struct ProjectCommands: Commands {
    let viewModel: ProjectPickerViewModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("menu.openFolder") {
                Task { await viewModel.openFolderFromPicker() }
            }
            .keyboardShortcut(ShortcutRegistry.shortcut(for: .openFolder).keyboardShortcut)
            Menu("menu.openRecent") {
                ForEach(viewModel.recentItems) { item in
                    Button(item.name) {
                        Task { await viewModel.openRecent(item) }
                    }
                    .disabled(!item.isAvailable)
                }
                Divider()
                Button("menu.clearRecents") {
                    viewModel.clearRecents()
                }
                .disabled(!viewModel.hasRecentProjects)
            }
        }
    }
}
