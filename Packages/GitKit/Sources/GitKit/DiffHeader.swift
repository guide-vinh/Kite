import CoreKit
import Foundation

/// The extended header of one `diff --git` section (the lines between `diff --git` and the first hunk).
///
/// Lines are recognised by their ASCII keyword prefix only; path text in them is ignored (it may be quoted, and the
/// request already carries the exact paths). An unknown header line fails the parse.
struct DiffHeader {
    typealias Bytes = ArraySlice<UInt8>

    static let ignoredPrefixes = ["index ", "--- ", "+++ ", "rename to ", "copy to "].map { Array($0.utf8) }
    static let similarityPrefix = Array("similarity index ".utf8)
    static let renameFromPrefix = Array("rename from ".utf8)
    static let copyFromPrefix = Array("copy from ".utf8)
    static let oldModePrefix = Array("old mode ".utf8)
    static let newModePrefix = Array("new mode ".utf8)
    static let newFileModePrefix = Array("new file mode ".utf8)
    static let deletedFileModePrefix = Array("deleted file mode ".utf8)
    static let binaryPrefix = Array("Binary files ".utf8)
    static let binarySuffix = Array(" differ".utf8)
    static let percentSign = UInt8(ascii: "%")
    static let maxSimilarity = 100
    /// A mode is six octal digits: three for the object type (`100` file, `120` symlink, `160` gitlink), three for
    /// the permissions.
    static let modeLength = 6
    static let modeTypeLength = 3
    static let octalDigits = UInt8(ascii: "0") ... UInt8(ascii: "7")

    private(set) var change = GitDiffChange.modified
    private(set) var similarity: Int?
    private(set) var oldMode: String?
    private(set) var newMode: String?
    private(set) var isBinary = false

    mutating func apply(_ line: Bytes) throws(GitError) {
        if Self.ignoredPrefixes.contains(where: { line.starts(with: $0) }) {
            return
        } else if let value = Self.value(line, after: Self.similarityPrefix) {
            similarity = try Self.percentage(value)
        } else if line.starts(with: Self.renameFromPrefix) {
            change = .renamed
        } else if line.starts(with: Self.copyFromPrefix) {
            change = .copied
        } else if let value = Self.value(line, after: Self.oldModePrefix) {
            oldMode = try Self.mode(value)
        } else if let value = Self.value(line, after: Self.newModePrefix) {
            newMode = try Self.mode(value)
        } else if let value = Self.value(line, after: Self.newFileModePrefix) {
            newMode = try Self.mode(value)
            change = .added
        } else if let value = Self.value(line, after: Self.deletedFileModePrefix) {
            oldMode = try Self.mode(value)
            change = .deleted
        } else if line.starts(with: Self.binaryPrefix), line.reversed().starts(with: Self.binarySuffix.reversed()) {
            isBinary = true
        } else {
            throw .parseFailed(detail: "unknown diff header line")
        }
    }

    /// The parsed file diff. A section with both `old mode` and `new mode` whose object types differ is a type change
    /// (git normally splits a type change into a delete and an add section; `GitDiffParser` merges those).
    func fileDiff(hunks: [GitDiffHunk]) -> GitFileDiff {
        var change = change
        if change == .modified, let oldMode, let newMode,
           oldMode.prefix(Self.modeTypeLength) != newMode.prefix(Self.modeTypeLength)
        {
            change = .typeChanged
        }
        return GitFileDiff(
            change: change, similarity: similarity, oldMode: oldMode, newMode: newMode,
            isBinary: isBinary, hunks: hunks
        )
    }

    private static func value(_ line: Bytes, after prefix: [UInt8]) -> Bytes? {
        line.starts(with: prefix) ? line.dropFirst(prefix.count) : nil
    }

    /// `<digits>%`, at most 100.
    private static func percentage(_ value: Bytes) throws(GitError) -> Int {
        let digits = value.dropLast()
        guard value.last == percentSign, !digits.isEmpty, digits.allSatisfy(DiffHunkHeader.decimalDigits.contains),
              let text = String(bytes: digits, encoding: .utf8),
              let number = Int(text), (0 ... maxSimilarity).contains(number)
        else {
            throw .parseFailed(detail: "diff similarity index")
        }
        return number
    }

    private static func mode(_ value: Bytes) throws(GitError) -> String {
        guard value.count == modeLength, value.allSatisfy(octalDigits.contains),
              let text = String(bytes: value, encoding: .utf8)
        else {
            throw .parseFailed(detail: "diff mode")
        }
        return text
    }
}
