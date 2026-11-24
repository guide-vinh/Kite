import Foundation

/// Finds the tasks a project offers by reading its manifest files only. Never runs `make`, `npm`, `swift` or any
/// other process (FR-RUN-02).
public protocol ProjectTaskDetecting: Sendable {
    /// Reads the manifests under `projectRoot` off the caller's actor. A failing manifest is reported in
    /// `failures` and never hides the tasks of the others.
    func detectTasks(in projectRoot: URL) async -> ProjectTaskDetection
}
