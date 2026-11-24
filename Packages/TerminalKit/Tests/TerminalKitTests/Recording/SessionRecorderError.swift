/// Why a session recording (or one of its setup commands) failed. No case carries a path or an environment value.
enum SessionRecorderError: Error, Equatable, Sendable {
    /// `confstr(_CS_PATH)` gave no system default path.
    case systemPathUnavailable
    /// The program is not on the PATH its script looks it up on (`ProgramLookup`).
    case programNotFound(String)
    /// A `.waitForOutput` step did not see its text in time (the step's text is kept; it is script input).
    case outputTimedOut(String)
    /// The child did not exit in time after the last step; its process group was SIGKILLed.
    case exitTimedOut
    /// The session produced more than `RecordingLimits.maximumRecordingBytes`.
    case recordingTooLarge
    /// Writing input to the master failed with this `errno`.
    case writeFailed(Int32)
    /// A setup command (name only) exited with this raw `waitpid` status instead of 0.
    case setupCommandFailed(String, status: Int32)
    /// A file the script needs in the fixture directory could not be found.
    case missingFixture(String)
}
