/// htop and fzf. Both are missing from the system default path on the recording machine, so their recording tests
/// skip and no recording exists; the scripts are here for a machine that has them.
extension SessionScriptCatalog {
    /// F1 in xterm's normal cursor-key mode (`ESC O P`).
    static let functionKeyF1: [UInt8] = [0x1B, 0x4F, 0x50]
    /// The fixed input list fzf reads (through `sh -c`, fzf's default for `FZF_DEFAULT_COMMAND`).
    static let fzfInputCommand = "printf 'alpha\\nbeta\\ngamma\\ndelta\\n'"

    /// htop refreshing every second (`-d 10`), F1 (help), then quit twice (`q` leaves help, `q` quits).
    static var htop: SessionScript {
        SessionScript(
            name: "htop",
            program: "htop",
            executableName: "htop",
            arguments: ["-d", "10"],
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
