import CoreKit
import Foundation

/// Ref lookups with `git rev-parse --verify --quiet <ref>`: exit 0 prints the object name, exit 1 means "no such
/// ref" (documented for `--quiet`); any other result is a failure. All refs passed start with `refs/` or are `HEAD`,
/// so none can be read as an option.
struct GitRefQueries: Sendable {
    static let subcommand = "rev-parse"
    static let verifyArguments = ["--verify", "--quiet"]
    static let headRef = "HEAD"
    static let stashRef = "refs/stash"
    static let branchRefPrefix = "refs/heads/"
    /// Peels the ref to a commit, so a branch ref pointing at a non-commit counts as missing.
    static let commitPeelSuffix = "^{commit}"
    static let missingExitCode: Int32 = 1
    static let lineTerminator = UInt8(ascii: "\n")

    private let commands: GitCommandRunner

    init(commands: GitCommandRunner) {
        self.commands = commands
    }

    /// The object name `ref` resolves to, or `nil` when it does not exist.
    func objectName(of ref: String, in root: URL) async throws(GitError) -> String? {
        let result = try await commands.run(
            Self.subcommand, arguments: Self.verifyArguments + [ref], in: root, timeout: GitKitTiming.refQueryTimeout
        )
        switch result.status {
        case .exited(0):
            return try Self.objectName(result.standardOutput)
        case .exited(Self.missingExitCode):
            return nil
        default:
            throw GitFailureClassifier.error(for: result)
        }
    }

    func branchExists(_ name: String, in root: URL) async throws(GitError) -> Bool {
        try await objectName(of: Self.branchRef(name) + Self.commitPeelSuffix, in: root) != nil
    }

    /// HEAD names a branch without commits (or a missing commit).
    func isHeadUnborn(in root: URL) async throws(GitError) -> Bool {
        try await objectName(of: Self.headRef, in: root) == nil
    }

    static func branchRef(_ name: String) -> String {
        branchRefPrefix + name
    }

    /// One ASCII hex object name followed by exactly one `\n`.
    static func objectName(_ output: Data) throws(GitError) -> String {
        let bytes = [UInt8](output)
        guard bytes.last == lineTerminator else {
            throw .parseFailed(detail: "rev-parse output not newline-terminated")
        }
        let name = bytes.dropLast()
        guard !name.isEmpty, name.allSatisfy(Self.isHexDigit), let text = String(bytes: name, encoding: .utf8) else {
            throw .parseFailed(detail: "rev-parse object name")
        }
        return text
    }

    /// Git prints object names in lowercase hex.
    private static let hexDigits = Set("0123456789abcdef".utf8)

    private static func isHexDigit(_ byte: UInt8) -> Bool {
        hexDigits.contains(byte)
    }
}
