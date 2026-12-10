import Foundation
import os

/// Connecting the version control panels (the Changes list, branches, commit, "This session", "Against <base>") to the
/// git services, once the shell environment is ready.
extension WorkspaceViewModel {
    /// Connects the version control panels to the git services once; a later call (a restarted run) refreshes.
    ///
    /// Keyed on the panel being attached, not on the services being resolved: the Quick Open index, a restored diff
    /// tab or an AI tab's session baseline may resolve them first, and the panel must still be attached then
    /// (GITSTATUSHANG: it stayed on "Reading git status…" for good, since a refresh does nothing before `attach`).
    func connectGit() async {
        guard !git.isAttached else {
            git.requestRefresh() // Restarted: pick up changes made while the window was closed.
            return
        }
        let resolvedBefore = gitServices != nil
        guard let gitServices = await resolveGitServices() else {
            services.logger.log(level: GitPanelTrace.level, "Git panel: no shell environment, not attached")
            return
        }
        guard !git.isAttached else { return } // Another run attached it meanwhile.
        services.logger.log(level: GitPanelTrace.level, """
            Git panel: connecting (services resolved by another caller first: \(resolvedBefore, privacy: .public))
            """)
        git.attach(gitServices.status)
        branchPopup.attach(gitServices.branches, trust: gitServices.trust)
        changes.attach(gitServices)
        editorTabs.diffService = gitServices.diff
        commit.attach(gitServices.commit, trust: gitServices.trust.map { ($0, project.url) })
        sessionChanges.attach(gitServices.snapshot)
        baseChanges.attach(snapshot: gitServices.snapshot, worktrees: gitServices.worktrees)
    }
}
