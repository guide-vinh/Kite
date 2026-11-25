import CoreKit
import Foundation

/// Parses `git worktree list --porcelain -z`. Pure: no I/O, no logging, no state.
///
/// Every attribute is `label[ value]` followed by NUL; a record ends with one more NUL (an empty attribute). The first
/// attribute of a record is `worktree <path>`; the first record is the main worktree. Labels: `HEAD <id>`,
/// `branch refs/heads/<name>`, `detached`, `bare`, `locked[ <reason>]`, `prunable[ <reason>]`. Unknown labels (newer
/// git) are ignored. Values are taken as they are, so a path or reason may hold spaces or newlines.
public struct GitWorktreeListParser: Sendable {
    static let terminator = UInt8(ascii: "\0")
    static let separator = UInt8(ascii: " ")
    static let worktreeLabel = "worktree"
    static let headLabel = "HEAD"
    static let branchLabel = "branch"
    static let detachedLabel = "detached"
    static let bareLabel = "bare"
    static let lockedLabel = "locked"
    static let prunableLabel = "prunable"
    static let branchRefPrefix = "refs/heads/"

    public init() {}

    /// Empty input gives no worktrees (git always lists at least the main one; the service checks that).
    public func parse(_ data: Data) throws(GitError) -> [GitWorktree] {
        let bytes = [UInt8](data)
        guard !bytes.isEmpty else { return [] }
        guard bytes.count >= 2, bytes[bytes.count - 1] == Self.terminator, bytes[bytes.count - 2] == Self.terminator
        else {
            throw .parseFailed(detail: "worktree list not NUL-terminated")
        }
        var worktrees: [GitWorktree] = []
        var attributes: [ArraySlice<UInt8>] = []
        for attribute in bytes.dropLast().split(separator: Self.terminator, omittingEmptySubsequences: false) {
            if attribute.isEmpty {
                try worktrees.append(worktree(attributes, isMain: worktrees.isEmpty))
                attributes = []
            } else {
                attributes.append(attribute)
            }
        }
        guard attributes.isEmpty else { throw .parseFailed(detail: "worktree list record not terminated") }
        return worktrees
    }

    private func worktree(_ attributes: [ArraySlice<UInt8>], isMain: Bool) throws(GitError) -> GitWorktree {
        guard let first = attributes.first, case let (label, path?) = try split(first), label == Self.worktreeLabel,
              !path.isEmpty
        else {
            throw .parseFailed(detail: "worktree record does not start with its path")
        }
        var worktree = GitWorktree(
            path: URL(fileURLWithPath: path, isDirectory: true),
            head: nil,
            branch: nil,
            isMain: isMain
        )
        var sawHead = false
        for attribute in attributes.dropFirst() {
            let (label, value) = try split(attribute)
            sawHead = try apply(label, value, to: &worktree) || sawHead
        }
        guard sawHead || worktree.isBare else { throw .parseFailed(detail: "worktree record without HEAD") }
        return worktree
    }

    /// Applies one attribute; returns whether it was `HEAD`.
    private func apply(_ label: String, _ value: String?, to worktree: inout GitWorktree) throws(GitError) -> Bool {
        switch label {
        case Self.worktreeLabel:
            throw .parseFailed(detail: "worktree record has two paths")
        case Self.headLabel:
            let id = try GitCommitID(hex: value ?? "")
            worktree.head = id.isNull ? nil : id
            return true
        case Self.branchLabel:
            guard let value, value.hasPrefix(Self.branchRefPrefix), value.count > Self.branchRefPrefix.count else {
                throw .parseFailed(detail: "worktree branch ref")
            }
            worktree.branch = String(value.dropFirst(Self.branchRefPrefix.count))
        case Self.detachedLabel:
            worktree.isDetached = true
        case Self.bareLabel:
            worktree.isBare = true
        case Self.lockedLabel:
            worktree.isLocked = true
            worktree.lockReason = value.flatMap { $0.isEmpty ? nil : $0 }
        case Self.prunableLabel:
            worktree.isPrunable = true
            worktree.prunableReason = value.flatMap { $0.isEmpty ? nil : $0 }
        default:
            break
        }
        return false
    }

    /// `label` and the value after the first space (`nil` when there is no space). Both strict UTF-8.
    private func split(_ attribute: ArraySlice<UInt8>) throws(GitError) -> (String, String?) {
        guard let space = attribute.firstIndex(of: Self.separator) else {
            return try (strict(attribute), nil)
        }
        return try (strict(attribute[..<space]), strict(attribute[(space + 1)...]))
    }

    private func strict(_ bytes: ArraySlice<UInt8>) throws(GitError) -> String {
        guard let text = String(bytes: bytes, encoding: .utf8) else {
            throw .parseFailed(detail: "worktree list invalid UTF-8")
        }
        return text
    }
}
