import CoreKit
import Foundation

/// The latest run across a relaunch (STATEFIX, `AppSettings.runResults`): its summary and Problems list come back when
/// the project opens; nothing runs again. The problems' paths are resolved against the disk again, so a file that
/// is gone meanwhile shows as unresolved.
extension RunPanelViewModel {
    /// Shows the project's remembered run, if any (from `init`).
    func restoreLatestRun() {
        guard let store, latestRun == nil,
              let saved = RunResultRecord.record(for: projectRoot, in: store.value(for: AppSettings.runResults))
        else {
            return
        }
        let run = saved.restoredRun
        restoringRunID = run.id
        latestRun = run
        guard let report = saved.report else {
            restoringRunID = nil
            return
        }
        let services = services
        let root = projectRoot
        parseTask = Task { [weak self] in
            let locations = await services.locations.locations(
                for: report.problems, runFolder: run.folder, projectRoot: root
            )
            guard let self, var current = latestRun, current.id == run.id else { return }
            current.problems = RunProblemList(report: report, locations: locations)
            restoringRunID = nil
            latestRun = current
        }
    }

    /// Writes the latest run (not while a remembered one is still being brought back).
    func persistLatestRun() {
        guard let store, let latestRun, latestRun.id != restoringRunID else {
            return
        }
        store.set(
            RunResultRecord.storing(
                RunResultRecord(project: projectRoot, run: latestRun), in: store.value(for: AppSettings.runResults),
                limit: Limits.maxRememberedStateProjects
            ),
            for: AppSettings.runResults
        )
    }
}
