/// One manifest file that could not give its tasks; the other files' tasks are still shown.
public struct ProjectTaskSourceFailure: Sendable, Equatable {
    /// The manifest's path relative to the project root (`Makefile`, `package.json`, ...).
    public let sourcePath: String
    public let error: ProjectTaskError

    public init(sourcePath: String, error: ProjectTaskError) {
        self.sourcePath = sourcePath
        self.error = error
    }
}
