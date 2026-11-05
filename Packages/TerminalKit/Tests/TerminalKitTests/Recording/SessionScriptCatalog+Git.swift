/// The git pager scripts: a temp repository with a few commits of generated content, shown through git's default
/// pager (`less` with git's default `LESS=FRX`). Content is long enough that the pager does not quit at once.
extension SessionScriptCatalog {
    /// Fixed identity and dates, so commits (and hashes) are the same on every machine; no system or global config.
    static let gitEnvironment = [
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_AUTHOR_NAME": "Kite Test",
        "GIT_AUTHOR_EMAIL": "kite@example.invalid",
        "GIT_COMMITTER_NAME": "Kite Test",
        "GIT_COMMITTER_EMAIL": "kite@example.invalid",
        "GIT_AUTHOR_DATE": "2026-01-01T12:00:00+0000",
        "GIT_COMMITTER_DATE": "2026-01-01T12:00:00+0000",
    ]
    private static let gitCommitCount = 4
    private static let gitLinesPerFile = 30

    /// `git log -p` of four commits through the pager: page forward, `q`.
    static var gitLogPatch: SessionScript {
        SessionScript(
            name: "git-log-p",
            program: "git",
            executableName: "git",
            arguments: ["log", "-p"],
            environment: gitEnvironment,
            setup: { setup in try await makeRepository(setup) },
            steps: [
                .waitForOutput("Author: Kite Test"), .pause(RecordingTiming.settle),
                .type(" "), .pause(RecordingTiming.settle),
                .type("q"),
            ]
        )
    }

    /// `git diff` of uncommitted changes to every file through the pager: page forward, `q`.
    static var gitDiff: SessionScript {
        SessionScript(
            name: "git-diff",
            program: "git",
            executableName: "git",
            arguments: ["diff"],
            environment: gitEnvironment,
            setup: { setup in
                try await makeRepository(setup)
                for number in 1 ... gitCommitCount {
                    try setup.write(fileText(number, revision: "changed"), to: fileName(number))
                }
            },
            steps: [
                .waitForOutput("diff --git"), .pause(RecordingTiming.settle),
                .type(" "), .pause(RecordingTiming.settle),
                .type("q"),
            ]
        )
    }

    /// `git init` on branch `main`, then one commit per generated file.
    private static func makeRepository(_ setup: SessionSetup) async throws {
        try await setup.run("git", ["init", "-q", "-b", "main"])
        for number in 1 ... gitCommitCount {
            try setup.write(fileText(number, revision: "first"), to: fileName(number))
            try await setup.run("git", ["add", fileName(number)])
            try await setup.run("git", ["commit", "-q", "-m", "Add generated file \(number)"])
        }
    }

    private static func fileName(_ number: Int) -> String {
        "file\(number).txt"
    }

    private static func fileText(_ number: Int, revision: String) -> String {
        (1 ... gitLinesPerFile).map { line in
            "file \(number) line \(line) \(revision) revision"
        }.joined(separator: "\n") + "\n"
    }
}
