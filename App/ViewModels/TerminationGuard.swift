import AppKit

/// Decides whether the app may quit (⌘Q): at once when no open document has unsaved changes; otherwise later, after
/// asking once per window with unsaved changes (Save All / Don't Save / Cancel, listing its dirty files), in open
/// order. Cancel (or a failed save) in any window cancels the quit.
@MainActor
final class TerminationGuard {
    /// The workspaces that may hold unsaved changes (the registry's open workspaces).
    private let workspaces: @MainActor () -> [WorkspaceViewModel]

    init(workspaces: @escaping @MainActor () -> [WorkspaceViewModel]) {
        self.workspaces = workspaces
    }

    /// The answer to `applicationShouldTerminate(_:)`. With unsaved changes it returns `.terminateLater` and, once
    /// every question is answered, calls `reply` with `true` (quit) or `false` (cancel the quit), as
    /// `NSApplication.reply(toApplicationShouldTerminate:)` expects.
    func shouldTerminate(reply: @escaping @MainActor (Bool) -> Void) -> NSApplication.TerminateReply {
        let dirty = workspaces().filter(\.editorTabs.isDirty)
        guard !dirty.isEmpty else {
            return .terminateNow
        }
        Task {
            for workspace in dirty {
                guard await workspace.confirmLeaving(.quit) else {
                    reply(false)
                    return
                }
            }
            reply(true)
        }
        return .terminateLater
    }
}
