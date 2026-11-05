/// What the recorder runs: a program found on the system default path, its arguments, the start size, extra
/// environment values, a setup that prepares files in the temp directory, and the scripted input.
struct SessionScript: Sendable {
    /// The recording's file name without extension, e.g. `git-log-p`.
    var name: String
    /// The `program` header value, e.g. `vim`.
    var program: String
    /// The executable's file name, looked up on the system default path only.
    var executableName: String
    /// Arguments after `argv[0]`; file names are relative to the temp working directory.
    var arguments: [String]
    /// Arguments that print the version on the first output line.
    var versionArguments: [String] = ["--version"]
    var size: TermRecordingSize = RecordingLimits.defaultSize
    /// Extra environment values (fixed, never from the developer's environment).
    var environment: [String: String] = [:]
    /// Prepares files in the temp directory before the program starts.
    var setup: @Sendable (SessionSetup) async throws -> Void = { _ in }
    var steps: [SessionScriptStep]
}
