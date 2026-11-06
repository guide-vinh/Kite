import CoreKit
import Foundation

/// Parses `git for-each-ref --format=<GitBranchListParser.format> refs/heads/`. Pure: no I/O, no logging, no state.
///
/// Every field ends with NUL and for-each-ref ends every record with `\n`, so a record is exactly `fieldCount`
/// NUL-terminated fields followed by `\n`. Fields are split by NUL only, so tabs or newlines inside a field are kept.
public struct GitBranchListParser: Sendable {
    /// `%(refname)`, `%(HEAD)`, `%(upstream:short)`, `%(committerdate:unix)`, `%(objectname:short)`,
    /// `%(contents:subject)`, each followed by `%00` (NUL).
    public static let format = [
        "%(refname)", "%(HEAD)", "%(upstream:short)", "%(committerdate:unix)", "%(objectname:short)",
        "%(contents:subject)",
    ].map { $0 + "%00" }.joined()
    static let fieldCount = 6
    static let fieldTerminator = UInt8(ascii: "\0")
    static let recordTerminator = UInt8(ascii: "\n")
    static let branchRefPrefix = Array("refs/heads/".utf8)
    static let currentMarker = "*"
    static let notCurrentMarker = " "

    public init() {}

    public func parse(_ data: Data) throws(GitError) -> [GitBranch] {
        let bytes = [UInt8](data)
        var branches: [GitBranch] = []
        var index = bytes.startIndex
        while index < bytes.endIndex {
            var fields: [ArraySlice<UInt8>] = []
            for _ in 0 ..< Self.fieldCount {
                guard let end = bytes[index...].firstIndex(of: Self.fieldTerminator) else {
                    throw .parseFailed(detail: "for-each-ref field not NUL-terminated")
                }
                fields.append(bytes[index ..< end])
                index = end + 1
            }
            guard index < bytes.endIndex, bytes[index] == Self.recordTerminator else {
                throw .parseFailed(detail: "for-each-ref record not newline-terminated")
            }
            index += 1
            try branches.append(branch(fields))
        }
        return branches
    }

    private func branch(_ fields: [ArraySlice<UInt8>]) throws(GitError) -> GitBranch {
        let upstream = try strict(fields[2])
        return try GitBranch(
            name: name(fields[0]),
            isCurrent: isCurrent(fields[1]),
            upstream: upstream.isEmpty ? nil : upstream,
            lastCommitDate: date(fields[3]),
            subject: String(decoding: fields[5], as: UTF8.self),
            shortOID: objectName(fields[4])
        )
    }

    /// `refs/heads/<name>` with a non-empty, valid UTF-8 name.
    private func name(_ field: ArraySlice<UInt8>) throws(GitError) -> String {
        guard field.starts(with: Self.branchRefPrefix) else {
            throw .parseFailed(detail: "for-each-ref refname prefix")
        }
        let name = try strict(field.dropFirst(Self.branchRefPrefix.count))
        guard !name.isEmpty else { throw .parseFailed(detail: "for-each-ref empty branch name") }
        return name
    }

    private func isCurrent(_ field: ArraySlice<UInt8>) throws(GitError) -> Bool {
        switch try strict(field) {
        case Self.currentMarker: true
        case Self.notCurrentMarker: false
        default: throw .parseFailed(detail: "for-each-ref HEAD marker")
        }
    }

    private func date(_ field: ArraySlice<UInt8>) throws(GitError) -> Date {
        guard let seconds = try Int(strict(field)) else {
            throw .parseFailed(detail: "for-each-ref committer date")
        }
        return Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    private func objectName(_ field: ArraySlice<UInt8>) throws(GitError) -> String {
        let text = try strict(field)
        guard !text.isEmpty, text.allSatisfy(\.isHexDigit) else {
            throw .parseFailed(detail: "for-each-ref object name")
        }
        return text
    }

    private func strict(_ bytes: ArraySlice<UInt8>) throws(GitError) -> String {
        guard let text = String(bytes: bytes, encoding: .utf8) else {
            throw .parseFailed(detail: "for-each-ref invalid UTF-8")
        }
        return text
    }
}
