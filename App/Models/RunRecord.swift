import CoreKit
import Foundation

/// The latest started run of a project task (step 47, FR-RUN-06): the Problems section shows it.
struct RunRecord: Sendable, Equatable, Identifiable {
    let id: UUID
    let task: ProjectTask
    /// The terminal tab the command was typed in.
    let tabID: UUID
    /// The folder the command runs in (relative problem paths are resolved against it first).
    let folder: URL
    var state: RunState = .running
    /// The tab's shell does not report command ends (FR-RUN-07): Problems offers Read Output.
    var needsShellIntegration = false
    /// `nil` until the run ended (or its output was read).
    var problems: RunProblemList?
    /// The tab's output is being read and parsed (Read Output, or the command's end).
    var isReadingOutput = false

    init(id: UUID = UUID(), task: ProjectTask, tabID: UUID, folder: URL) {
        self.id = id
        self.task = task
        self.tabID = tabID
        self.folder = folder
    }
}
