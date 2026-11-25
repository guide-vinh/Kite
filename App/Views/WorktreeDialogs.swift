import SwiftUI

/// A project window's worktree dialogs (G5): New AI Session in New Worktree…'s name sheet and Remove Worktree…'s
/// alerts, shown only in the window of the project they were started from. A view of its own in the window's
/// background, each alert on its own view, so no two dialogs share a view.
struct WorktreeDialogs: View {
    let actions: WorktreeActions
    let project: URL
    @Environment(\.locale) private var locale

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .sheet(item: sheetBinding) { prompt in
                WorktreeNameSheet(prompt: prompt, cancel: actions.launcher.cancel)
                    .interactiveDismissDisabled(prompt.isCreating)
            }
            .background {
                WorktreeRemovalAlerts(removal: actions.removal, project: project)
            }
    }

    private var sheetBinding: Binding<WorktreeNamePromptViewModel?> {
        Binding(
            get: {
                guard let prompt = actions.launcher.prompt, prompt.project == project else {
                    return nil
                }
                return prompt
            },
            set: { newValue in
                if newValue == nil {
                    actions.launcher.cancel()
                }
            }
        )
    }
}
