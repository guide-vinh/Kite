import SwiftUI

/// File menu: Open Folder… (⌘O) and Open Recent, replacing the default New items. An opened project goes where
/// `ProjectWindowRouter` puts it: the window that holds it, the current window or a new one. Open failures go to the
/// key project window's banner, or to the Welcome window's banner when no project window is key.
struct ProjectCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    let viewModel: ProjectPickerViewModel
    /// Where opened projects go (`ProjectWindowRouter`; commands do not see a view's environment).
    let router: ProjectWindowRouter
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("menu.openFolder") {
                let errors = workspace?.errors
                Task {
                    await present(viewModel.openFolderFromPicker(reportingTo: errors))
                }
            }
            .keyboardShortcut(keymap.shortcut(for: .openFolder))
            Menu("menu.openRecent") {
                ForEach(viewModel.recentItems) { item in
                    Button(item.name) {
                        let errors = workspace?.errors
                        Task {
                            await present(viewModel.openRecent(item, reportingTo: errors))
                        }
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

    private func present(_ project: Project?) {
        guard let project else {
            return // Cancelled, or the error is already shown.
        }
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router).present(project)
    }
}
