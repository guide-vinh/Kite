import CoreKit
import Foundation

/// AUTORESUME: the AI sessions running when Sparkle relaunches Kite into an update start again in their restored tabs.
/// Right before the relaunch (`UpdatesViewModel.willRelaunchForUpdate`) the open projects' tabs that run an agent are
/// written to the one-shot marker; at the next launch the marker is taken out of the store (`UpdateRelaunchResumes`)
/// and each project's terminal panel resumes its own tabs after the restore (`TerminalTabsViewModel+UpdateResume`).
extension AppEnvironment {
    /// This launch's resumes: the marker is read and removed now, before any project restores its tabs.
    static func updateRelaunchResumes(store: any SettingsStore, bundle: Bundle) -> UpdateRelaunchResumes {
        UpdateRelaunchResumes.consume(store: store, currentBuild: buildIdentity(of: bundle), now: Date())
    }

    /// Writes the marker from `registry`'s open projects when `updates` announces the relaunch.
    static func recordUpdateResumes(
        on updates: UpdatesViewModel, registry: WorkspaceRegistry, store: any SettingsStore, bundle: Bundle
    ) {
        let build = buildIdentity(of: bundle)
        updates.willRelaunchForUpdate = { [weak registry] in
            guard let registry else {
                return
            }
            let projects = registry.openWorkspaces.map { workspace in
                (project: workspace.project.url, agents: workspace.terminal.tabs.map { $0.runningAgent?.kind })
            }
            UpdateRelaunchResumes.record(projects, store: store, build: build, now: Date())
        }
    }

    /// The version and build (`AppVersion`) that tell the updated app from the one that wrote the marker; empty for a
    /// bundle without a version.
    static func buildIdentity(of bundle: Bundle) -> String {
        AppVersion(bundle: bundle).map { "\($0.version) (\($0.build))" } ?? ""
    }
}
