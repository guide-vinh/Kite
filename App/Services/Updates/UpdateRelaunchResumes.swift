import CoreKit
import Foundation

/// The AI sessions to start again after an update relaunch (AUTORESUME), one instance per app run, built by the
/// composition root (`AppEnvironment+UpdateResume`). At launch it takes the one-shot marker out of the store
/// (`consume`): the marker is removed whatever it says, and its tabs are kept only when this launch follows the update
/// that wrote it (`UpdateRelaunchMarker.isApplicable`). Each project's terminal panel takes its own tabs once, when its
/// remembered tabs are restored (`TerminalTabsViewModel+UpdateResume`); a project opened later in the run finds none.
@MainActor
final class UpdateRelaunchResumes {
    /// How the resumes are paced (`Timing.updateResume…`, `Limits.updateResumeReadinessChecks`; tests shorten them).
    struct Pacing: Sendable {
        var firstDelay: Duration = Timing.updateResumeFirstDelay
        var stagger: Duration = Timing.updateResumeStagger
        var retryInterval: Duration = Timing.updateResumeRetryInterval
        var readinessChecks: Int = Limits.updateResumeReadinessChecks
    }

    /// Waits `duration` (a `Task.sleep` in the app); returns `false` when the wait was cancelled.
    typealias Sleeper = @MainActor (Duration) async -> Bool

    let pacing: Pacing
    let sleep: Sleeper
    private var entries: [UpdateRelaunchMarker.Entry]

    init(
        entries: [UpdateRelaunchMarker.Entry], pacing: Pacing = Pacing(),
        sleep: @escaping Sleeper = UpdateRelaunchResumes.taskSleep
    ) {
        self.entries = entries
        self.pacing = pacing
        self.sleep = sleep
    }

    /// The real wait.
    static let taskSleep: Sleeper = { duration in
        do {
            try await Task.sleep(for: duration)
            return true
        } catch {
            return false // Cancelled: the panel closed; nothing more is typed.
        }
    }

    /// Reads and removes the marker in `store`; the tabs it names when this launch (`currentBuild`, `now`) follows its
    /// update.
    static func consume(store: any SettingsStore, currentBuild: String, now: Date) -> UpdateRelaunchResumes {
        guard let marker = store.value(for: AppSettings.updateRelaunchMarker) else {
            return UpdateRelaunchResumes(entries: [])
        }
        store.set(nil, for: AppSettings.updateRelaunchMarker) // One-shot: never read by a second launch.
        let applies = marker.isApplicable(
            currentBuild: currentBuild, now: now, maxAge: Timing.updateResumeMarkerMaxAge
        )
        return UpdateRelaunchResumes(entries: applies ? marker.entries : [])
    }

    /// Writes the marker for `projects` (the open projects and their tabs' running agents, strip order), or removes a
    /// stale one when no tab runs an agent.
    static func record(
        _ projects: [(project: URL, agents: [TerminalAgentKind?])], store: any SettingsStore, build: String, now: Date
    ) {
        store.set(
            UpdateRelaunchMarker.make(projects: projects, build: build, now: now),
            for: AppSettings.updateRelaunchMarker
        )
    }

    /// `project`'s tabs to resume, once: a second call returns none.
    func take(project: URL) -> [UpdateRelaunchMarker.Entry] {
        let key = project.standardizedFileURL
        let taken = entries.filter { $0.project.standardizedFileURL == key }
        entries.removeAll { $0.project.standardizedFileURL == key }
        return taken
    }
}
