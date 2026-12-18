import os

/// The level of the Changes panel's connection and refresh lines (`GitPanelViewModel`,
/// `WorkspaceViewModel.connectGit`): notice in Debug builds, so the hosted live checks can read them back with `log
/// show` (GITSTATUSHANG); debug
/// otherwise. The lines hold states and times only — never a path.
enum GitPanelTrace {
    #if DEBUG
        static let level = OSLogType.default
    #else
        static let level = OSLogType.debug
    #endif
}
