/// htop and fzf: not part of the system, so they are looked up on the recording machine's login-shell PATH
/// (`ProgramLookup.loginShellPath`, Supervisor decision 2026-11-20). A machine without them skips their recording
/// tests; the replay tests need no program (they read the committed fixtures).
extension SessionScriptCatalog {
    /// F1 in xterm's normal cursor-key mode (`ESC O P`).
    static let functionKeyF1: [UInt8] = [0x1B, 0x4F, 0x50]
    /// The fixed input list fzf reads (through `sh -c`, fzf's default for `FZF_DEFAULT_COMMAND`).
    static let fzfInputCommand = "printf 'alpha\\nbeta\\ngamma\\ndelta\\n'"

    /// htop showing only `launchd` (`-p 1`: no process of the recording machine's user, no command line of theirs),
    /// refreshing every second (`-d 10`), F1 (help), then quit twice (`q` leaves help, `q` quits).
    static var htop: SessionScript {
        SessionScript(
            name: "htop",
            program: "htop",
            executableName: "htop",
            lookup: .loginShellPath,
            arguments: ["-d", "10", "-p", "1"],
            steps: [
                .waitForOutput("PID"), .pause(RecordingTiming.htopRun),
                .send(functionKeyF1), .pause(RecordingTiming.settle),
                .type("q"), .pause(RecordingTiming.settle),
                .type("q"),
            ]
        )
    }

    /// fzf over a fixed list: type a query, Enter.
    static var fzf: SessionScript {
        SessionScript(
            name: "fzf",
            program: "fzf",
            executableName: "fzf",
            lookup: .loginShellPath,
            arguments: [],
            environment: ["FZF_DEFAULT_COMMAND": fzfInputCommand],
            steps: [
                .waitForOutput("gamma"), .pause(RecordingTiming.settle),
                .type("bet"), .pause(RecordingTiming.settle),
                .type(enter),
            ]
        )
    }
}
