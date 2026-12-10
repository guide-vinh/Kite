import SwiftUI

extension EnvironmentValues {
    /// The app's worktree actions (G5), set on every project window; `nil` (renders, tests) shows no worktree dialogs
    /// and no Remove Worktree… in the rail's context menu.
    @Entry var worktreeActions: WorktreeActions?
}
