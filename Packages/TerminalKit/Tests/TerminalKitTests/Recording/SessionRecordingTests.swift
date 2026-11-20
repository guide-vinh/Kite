import Testing

/// Opt-in: records the scripted sessions into `Fixtures/sessions/`. Disabled unless `KITE_RECORD_SESSION` is `all`
/// or the script's name, so `make test` never records. A program missing from the PATH its script looks it up on
/// (the system default path; the login-shell PATH for htop and fzf, `ProgramLookup`) skips its test with a reason;
/// nothing is ever installed. The login shell runs only when that recording is requested.
///
/// `KITE_RECORD_SESSION=<name> swift test --package-path Packages/TerminalKit --filter SessionRecording`
@Suite("SessionRecording (opt-in)", .serialized)
struct SessionRecordingTests {
    private static func record(_ script: SessionScript) async throws {
        let file = try await SessionRecorder(outputDirectory: SessionFixtures.directory).record(script)
        let recording = try SessionFixtures.loadRecording(named: script.name)
        #expect(file.lastPathComponent == "\(script.name).\(SessionFixtures.recordingExtension)")
        #expect(!recording.outputBytes.isEmpty)
    }

    /// Whether `name` is on the login-shell PATH; `true` when its recording is not requested, so that `make test`
    /// never starts the login shell (the opt-in trait skips the test then).
    private static func isOnLoginShellPath(_ name: String) async -> Bool {
        guard SessionRecordingSwitch.isRecordingRequested(name) else {
            return true
        }
        return await LoginShellPath.hasExecutable(named: name)
    }

    @Test(
        .enabled(
            if: SystemPath.hasExecutable(named: "vim"),
            "vim is not installed on the system path; recording skipped"
        ),
        .enabled(if: SessionRecordingSwitch.isRecordingRequested("vim"), "opt-in: KITE_RECORD_SESSION=all or vim")
    )
    func vim() async throws {
        try await Self.record(SessionScriptCatalog.vim)
    }

    @Test(
        .enabled(
            if: SystemPath.hasExecutable(named: "less"),
            "less is not installed on the system path; recording skipped"
        ),
        .enabled(if: SessionRecordingSwitch.isRecordingRequested("less"), "opt-in: KITE_RECORD_SESSION=all or less")
    )
    func less() async throws {
        try await Self.record(SessionScriptCatalog.less)
    }

    @Test(
        .enabled(
            if: SystemPath.hasExecutable(named: "git"),
            "git is not installed on the system path; recording skipped"
        ),
        .enabled(
            if: SessionRecordingSwitch.isRecordingRequested("git-log-p"),
            "opt-in: KITE_RECORD_SESSION=all or git-log-p"
        )
    )
    func gitLogPatch() async throws {
        try await Self.record(SessionScriptCatalog.gitLogPatch)
    }

    @Test(
        .enabled(
            if: SystemPath.hasExecutable(named: "git"),
            "git is not installed on the system path; recording skipped"
        ),
        .enabled(
            if: SessionRecordingSwitch.isRecordingRequested("git-diff"),
            "opt-in: KITE_RECORD_SESSION=all or git-diff"
        )
    )
    func gitDiff() async throws {
        try await Self.record(SessionScriptCatalog.gitDiff)
    }

    @Test(
        .enabled(if: SessionRecordingSwitch.isRecordingRequested("htop"), "opt-in: KITE_RECORD_SESSION=all or htop"),
        .enabled("htop is not installed on the login-shell PATH; recording skipped") {
            await Self.isOnLoginShellPath("htop")
        }
    )
    func htop() async throws {
        try await Self.record(SessionScriptCatalog.htop)
    }

    @Test(
        .enabled(if: SessionRecordingSwitch.isRecordingRequested("fzf"), "opt-in: KITE_RECORD_SESSION=all or fzf"),
        .enabled("fzf is not installed on the login-shell PATH; recording skipped") {
            await Self.isOnLoginShellPath("fzf")
        }
    )
    func fzf() async throws {
        try await Self.record(SessionScriptCatalog.fzf)
    }
}
