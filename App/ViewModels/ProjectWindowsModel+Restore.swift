import Foundation

/// Launch restore: the windows of the previous run join the model once, before any window reads its record. Both the
/// Welcome window (Kite's own restore) and a project window the system restored wait for the same run, so whichever
/// comes first, the window finds its record, and the Welcome window then opens only the ids that have no view yet.
extension ProjectWindowsModel {
    /// Loads the previous run's windows once per app run (later calls wait for the first one, then return).
    func restoreIfNeeded() async {
        if let restoreTask {
            await restoreTask.value
            return
        }
        let task = Task { @MainActor [weak self] in
            guard let self else {
                return
            }
            let restored = await loadRestorable()
            addRestored(restored)
            hasRestored = true
            logger.info("Restored \(restored.count, privacy: .public) project windows")
        }
        restoreTask = task
        await task.value
    }

    /// Plans the project window closed last again, with its projects, its active one and its frame, and returns its new
    /// id (FR-PRJ-13); `nil` when there is none, or when other windows hold all its projects by now.
    func planLastClosedWindow() -> ProjectWindowID? {
        guard let closed = takeLastClosed() else {
            return nil
        }
        let planned = ProjectWindowRecord(
            projects: closed.projects, active: closed.active, isFullScreen: closed.isFullScreen, frame: closed.frame
        )
        addRestored([planned])
        return record(for: planned.id)?.id
    }

    /// The windows that have a record but no view yet (to open after the launch restore), in order.
    var windowsWithoutView: [ProjectWindowID] {
        records.map(\.id).filter { !hasView($0) }
    }
}
