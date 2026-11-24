import CoreKit
import Foundation

/// Scripted `ProjectTaskDetecting` (step 47): answers `detection` and counts the calls; reads nothing from disk.
actor FakeProjectTaskDetector: ProjectTaskDetecting {
    private(set) var detection = ProjectTaskDetection(tasks: [], failures: [])
    private(set) var calls = 0
    /// The roots asked for, in order.
    private(set) var roots: [URL] = []

    func set(_ detection: ProjectTaskDetection) {
        self.detection = detection
    }

    func set(tasks: [ProjectTask], failures: [ProjectTaskSourceFailure] = []) {
        detection = ProjectTaskDetection(tasks: tasks, failures: failures)
    }

    func detectTasks(in projectRoot: URL) async -> ProjectTaskDetection {
        calls += 1
        roots.append(projectRoot)
        return detection
    }
}
