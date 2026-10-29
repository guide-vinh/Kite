import CoreKit
import Foundation

/// Finds the repository containing a folder and its in-progress operation with ONE `git rev-parse`.
struct RepositoryProbe: Sendable {
    static let subcommand = "rev-parse"
    static let arguments = [
        "--path-format=absolute",
        "--show-toplevel",
        "--git-path", "MERGE_HEAD",
        "--git-path", "rebase-merge",
        "--git-path", "rebase-apply",
    ]
    /// Top-level, MERGE_HEAD, rebase-merge, rebase-apply.
    static let expectedLineCount = 4
    static let lineTerminator = UInt8(ascii: "\n")

    private let commands: GitCommandRunner

    init(commands: GitCommandRunner) {
        self.commands = commands
    }

    func locate(_ folder: URL) async throws(GitError) -> RepositoryLocation {
        let result = try await commands.run(
            Self.subcommand, arguments: Self.arguments, in: folder, timeout: GitKitTiming.repositoryProbeTimeout
        )
        guard result.succeeded else {
            throw GitFailureClassifier.error(for: result)
        }
        let lines = try Self.lines(result.standardOutput)
        let root = URL(fileURLWithPath: lines[0], isDirectory: true)
        return RepositoryLocation(root: root, operation: Self.operation(
            mergeHead: lines[1], rebaseMerge: lines[2], rebaseApply: lines[3]
        ))
    }

    /// Exactly `expectedLineCount` non-empty lines, each terminated by `\n`, each strict UTF-8.
    /// A root path containing a newline therefore fails here (documented limitation).
    static func lines(_ output: Data) throws(GitError) -> [String] {
        let bytes = [UInt8](output)
        guard bytes.last == lineTerminator else {
            throw .parseFailed(detail: "rev-parse output not newline-terminated")
        }
        let pieces = bytes.dropLast().split(separator: lineTerminator, omittingEmptySubsequences: false)
        guard pieces.count == expectedLineCount else {
            throw .parseFailed(detail: "rev-parse line count")
        }
        var lines: [String] = []
        for piece in pieces {
            guard !piece.isEmpty, let line = String(bytes: piece, encoding: .utf8) else {
                throw .parseFailed(detail: "rev-parse line")
            }
            lines.append(line)
        }
        return lines
    }

    /// Rebase is checked first: a rebase that replays a merge commit can also leave MERGE_HEAD behind.
    private static func operation(mergeHead: String, rebaseMerge: String, rebaseApply: String) -> GitOperation {
        let files = FileManager.default
        if files.fileExists(atPath: rebaseMerge) || files.fileExists(atPath: rebaseApply) {
            return .rebasing
        }
        if files.fileExists(atPath: mergeHead) {
            return .merging
        }
        return .none
    }
}
