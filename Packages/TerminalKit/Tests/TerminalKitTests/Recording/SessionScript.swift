/// What the recorder runs: a program found on the system default path (or the login-shell PATH, `lookup`), its
/// arguments, the start size, extra environment values, a setup that prepares files in the temp directory, and the
/// scripted input.
struct SessionScript: Sendable {
    /// The recording's file name without extension, e.g. `git-log-p`.
    var name: String
    /// The `program` header value, e.g. `vim`.
    var program: String
    /// The executable's file name, looked up as `lookup` says.
    var executableName: String
    /// Where `executableName` is looked up. The child's own `PATH` is the system default path either way.
    var lookup: ProgramLookup = .systemPath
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
