/// Durations of the Run segment (step 47).
extension Timing {
    /// Quiet time after the last file event naming a manifest folder before the tasks are detected again
    /// (FR-RUN-10): a branch switch or `npm install` writes many files; detection runs once after them.
    static let runManifestDebounce: Duration = .milliseconds(500)
    /// How long a run tab's shell may stay `.waiting` for its first shell integration mark before the Problems list
    /// says automatic problems need shell integration (FR-RUN-07). zsh sends its first mark at the first prompt, well
    /// within this.
    static let runShellIntegrationGrace: Duration = .seconds(3)
}
