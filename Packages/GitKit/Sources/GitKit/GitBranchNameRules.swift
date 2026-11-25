import CoreKit
import Foundation

/// The branch names Kite accepts for a new worktree, without running git. Pure: no I/O, no state.
///
/// `formatIssues(for:)` follows `git check-ref-format --branch` (refs.c `check_refname_format` on
/// `refs/heads/<name>`, plus the `-` and `HEAD` checks of `check_branch_ref`), byte by byte on the UTF-8 form, so
/// non-ASCII letters are fine. `issues(for:existingBranches:existingFolderNames:)` adds `@` (git accepts it, but it
/// means HEAD) and the collisions.
public enum GitBranchNameRules {
    /// The prefix of suggested names: `ai-session-1`, `ai-session-2`, … (a git ref, not UI text).
    public static let suggestionPrefix = "ai-session-"
    static let firstSuggestionNumber = 1
    static let headName = "HEAD"
    static let headShorthand = "@"
    static let optionPrefix = "-"
    static let lockSuffix = Array(".lock".utf8)
    static let slash = UInt8(ascii: "/")
    static let dot = UInt8(ascii: ".")
    static let atSign = UInt8(ascii: "@")
    static let openBrace = UInt8(ascii: "{")
    /// Bytes git rejects anywhere in a ref besides control characters: space `~ ^ : ? * [ \`.
    static let forbiddenBytes = Set(" ~^:?*[\\".utf8)
    static let firstPrintableByte: UInt8 = 0x20
    static let deleteByte: UInt8 = 0x7F
    /// In a folder name `/` would nest folders; the slug uses this instead.
    static let slugSeparator = "-"

    /// Every problem of `name` for a new worktree branch; empty when usable.
    public static func issues(
        for name: String,
        existingBranches: [String],
        existingFolderNames: [String]
    ) -> [GitBranchNameIssue] {
        var issues = formatIssues(for: name)
        if name == headShorthand {
            issues.append(.reservedName)
        }
        guard issues.isEmpty else { return issues }
        issues += collisions(of: name, with: existingBranches)
        let folder = slug(for: name)
        if let taken = existingFolderNames.first(where: { sameIgnoringCase($0, folder) }) {
            issues.append(.folderExists(name: taken))
        }
        return issues
    }

    /// The rules of `git check-ref-format --branch` (run outside a repository, so `@{-1}` is not expanded).
    public static func formatIssues(for name: String) -> [GitBranchNameIssue] {
        guard !name.isEmpty else { return [.empty] }
        var issues: [GitBranchNameIssue] = []
        if name.hasPrefix(optionPrefix) {
            issues.append(.startsWithDash)
        }
        if name == headName {
            issues.append(.reservedName)
        }
        let bytes = Array(name.utf8)
        if bytes.contains(where: isForbidden) {
            issues.append(.forbiddenCharacter)
        }
        if contains(bytes, [dot, dot]) {
            issues.append(.doubleDot)
        }
        if contains(bytes, [atSign, openBrace]) {
            issues.append(.atBrace)
        }
        issues += componentIssues(bytes)
        if bytes.last == dot {
            issues.append(.endsWithDot)
        }
        return issues
    }

    /// The folder name of a worktree for `name`: every `/` becomes `-`.
    public static func slug(for name: String) -> String {
        name.replacingOccurrences(of: "/", with: slugSeparator)
    }

    /// `ai-session-<n>` with the smallest n ≥ 1 that has no issue.
    public static func suggestion(existingBranches: [String], existingFolderNames: [String]) -> String {
        // Each taken name blocks at most one n, so a free one is found within count + 1 tries.
        var number = firstSuggestionNumber
        while !issues(
            for: suggestionPrefix + String(number), existingBranches: existingBranches,
            existingFolderNames: existingFolderNames
        ).isEmpty {
            number += 1
        }
        return suggestionPrefix + String(number)
    }

    /// A branch of the same name (ignoring case) and the D/F collisions `a` vs `a/b` both ways.
    private static func collisions(of name: String, with branches: [String]) -> [GitBranchNameIssue] {
        if let same = branches.first(where: { sameIgnoringCase($0, name) }) {
            return [.branchExists(existing: same)]
        }
        let folded = name.lowercased()
        let conflict = branches.first { branch in
            let other = branch.lowercased()
            return folded.hasPrefix(other + "/") || other.hasPrefix(folded + "/")
        }
        return conflict.map { [.branchPathConflict(existing: $0)] } ?? []
    }

    /// Empty parts (leading, trailing or double `/`), parts starting with `.` or ending in `.lock`.
    private static func componentIssues(_ bytes: [UInt8]) -> [GitBranchNameIssue] {
        let components = bytes.split(separator: slash, omittingEmptySubsequences: false)
        var issues: [GitBranchNameIssue] = []
        if components.contains(where: \.isEmpty) {
            issues.append(.emptyComponent)
        }
        if components.contains(where: { $0.first == dot }) {
            issues.append(.componentStartsWithDot)
        }
        if components.contains(where: { $0.suffix(lockSuffix.count).elementsEqual(lockSuffix) }) {
            issues.append(.componentEndsWithLock)
        }
        return issues
    }

    private static func isForbidden(_ byte: UInt8) -> Bool {
        byte < firstPrintableByte || byte == deleteByte || forbiddenBytes.contains(byte)
    }

    private static func contains(_ bytes: [UInt8], _ pair: [UInt8]) -> Bool {
        zip(bytes, bytes.dropFirst()).contains { $0 == pair[0] && $1 == pair[1] }
    }

    /// Case-insensitive and canonically equivalent (NFC and NFD forms of a letter match), like the macOS file system.
    static func sameIgnoringCase(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive]) == .orderedSame
    }
}
