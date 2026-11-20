/// The result of one task detection: every task found, plus the manifests that failed.
public struct ProjectTaskDetection: Sendable, Equatable {
    /// Makefile targets, then package scripts, then Swift package tasks; each group in its own order.
    public let tasks: [ProjectTask]
    public let failures: [ProjectTaskSourceFailure]

    public init(tasks: [ProjectTask], failures: [ProjectTaskSourceFailure]) {
        self.tasks = tasks
        self.failures = failures
    }
}
