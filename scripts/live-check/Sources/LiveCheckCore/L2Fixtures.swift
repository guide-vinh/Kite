import Foundation

/// The fixture folders the LC2 terminal / single-file / Run checks make under the harness's fixtures folder (and remove
/// afterwards): neutral names, plain text, nothing that reaches the network. The Run sample's only task prints
/// compiler-style lines from a shell script and exits 1 (so `make` exits 2); it runs nothing else.
public enum L2Fixtures {
    /// Everything these checks make lives under `fixtures/lc2/`.
    public static let root = "lc2"

    // MARK: Single-file open (FR-PRJ-11)

    /// Two projects (folders opened by path) and their files.
    public static let notesProject = "lc2/sfo/notes"
    public static let notesFiles = ["alpha.txt", "beta.txt", "gamma.txt"]
    public static let otherProject = "lc2/sfo/other"
    public static let otherFile = "other.txt"
    /// A folder no check opens as a project: its files are "outside every project".
    public static let looseFolder = "lc2/sfo/loose"
    public static let looseFile = "loose.txt"
    /// Made unreadable (`chmod 000`) by `L2.sfo.unreadable`, readable again in its cleanup.
    public static let lockedFile = "locked.txt"
    /// Opened with no project window: its folder becomes the project.
    public static let soloFolder = "lc2/sfo/solo"
    public static let soloFile = "solo.txt"
    /// A repository whose file sits two folders down: opened from the system, the repository opens as the project
    /// and the tree reveals the file (`L2.sfo.reveal`, `L2.sfo.cold`).
    public static let repoProject = "lc2/sfo/repo"
    public static let repoFileFolder = "lc2/sfo/repo/src/app"
    public static let repoFile = "config.json"
    /// The folders between repo and its file, outermost first: expanded when the tree reveals the file.
    public static let repoFileAncestors = ["src", "app"]

    /// One line naming the file, so the editor text tells which file is shown.
    public static func text(of file: String) -> String {
        "lc2 sample \(file)\n"
    }

    // MARK: Pager file (`L2.term.keys`: `less` on the alternate screen)

    public static let pagerFile = "lc2/pager.txt"
    public static let pagerPrefix = "L2V-"

    /// `Limits.l2PagerLines` numbered lines `L2V-0001`… (more than a screen, so `less +G` can page up).
    public static var pagerText: String {
        (1 ... Limits.l2PagerLines).map { pagerPrefix + String(format: "%04d", $0) }.joined(separator: "\n") + "\n"
    }

    // MARK: Run sample (FR-RUN-01, -06, -08)

    public static let runProject = "lc2/run-sample"
    public static let taskName = "check"
    public static let taskDescription = "Print sample compiler lines"
    public static let makefile = "Makefile"
    public static let script = "tools/diagnostics.sh"
    public static let sourceFile = "Sources/Main.swift"
    /// `make check` ends with the script's exit 1 → make's own exit status 2.
    public static let makeExitStatus = 2

    /// One rule with a `## description`; the recipe line is tab-indented (make's syntax).
    public static let makefileText = "\(taskName): ## \(taskDescription)\n\t@sh \(script)\n"

    /// A problem the script prints (path as printed, 1-based line and column).
    public struct Problem: Sendable, Equatable {
        public let severity: String
        public let path: String
        public let line: Int
        public let column: Int
        public let message: String

        public var printed: String {
            "\(path):\(line):\(column): \(severity.lowercased()): \(message)"
        }

        public var fileName: String {
            URL(fileURLWithPath: path).lastPathComponent
        }
    }

    /// In output order: one error and one warning in `Sources/Main.swift`, one warning in a file that does not exist.
    public static let problems = [
        Problem(severity: "Error", path: sourceFile, line: 3, column: 5, message: "use of unknown name missingName"),
        Problem(severity: "Warning", path: sourceFile, line: 6, column: 9, message: "value unused was never read"),
        Problem(
            severity: "Warning",
            path: "Sources/Gone.swift",
            line: 2,
            column: 1,
            message: "sample line for a gone file"
        ),
    ]

    public static var errorCount: Int {
        problems.filter { $0.severity == "Error" }.count
    }

    public static var warningCount: Int {
        problems.filter { $0.severity == "Warning" }.count
    }

    /// `printf` per problem (single-quoted words, no quote inside), then exit 1.
    public static var scriptText: String {
        let lines = problems.map { "printf '%s\\n' '\($0.printed)'" }
        return (["#!/bin/sh"] + lines + ["exit 1"]).joined(separator: "\n") + "\n"
    }

    /// Eight short lines; the problems point at lines 3 and 6.
    public static let sourceText = (1 ... 8).map { "let line\($0) = \($0)" }.joined(separator: "\n") + "\n"
}
