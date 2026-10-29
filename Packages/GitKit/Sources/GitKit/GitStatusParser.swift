import CoreKit
import Foundation

/// Parses the output of `git status --porcelain=v2 -z --branch`. Pure: no I/O, no logging, no state.
public struct GitStatusParser: Sendable {
    public init() {}

    public func parse(_ data: Data) throws(GitError) -> GitStatus {
        let entries = try PorcelainV2Framing.entries([UInt8](data))
        var headers = BranchHeaders()
        var changes: [GitFileChange] = []
        var index = entries.startIndex
        while index < entries.endIndex {
            let entry = entries[index]
            index += 1
            let type = try recordType(entry)
            if type == PorcelainV2.headerPrefix {
                try headers.apply(PorcelainV2Framing.string(entry.dropFirst(PorcelainV2.prefixLength)))
            } else if type == PorcelainV2.renamedOrCopiedPrefix {
                guard index < entries.endIndex else {
                    throw .parseFailed(detail: "missing original path")
                }
                try changes.append(StatusRecordParser.renamedOrCopied(entry, originalPath: entries[index]))
                index += 1
            } else {
                try changes.append(change(entry, type: type))
            }
        }
        return try GitStatus(branch: headers.branchInfo(), changes: changes)
    }

    /// The first byte of an entry, which must be followed by a field separator.
    private func recordType(_ entry: ArraySlice<UInt8>) throws(GitError) -> UInt8 {
        let prefix = entry.prefix(PorcelainV2.prefixLength)
        guard prefix.count == PorcelainV2.prefixLength,
              prefix.last == PorcelainV2.fieldSeparator,
              let type = prefix.first
        else {
            throw .parseFailed(detail: "unknown record type")
        }
        return type
    }

    /// Records other than headers and `2` records, which need the following entry.
    private func change(_ entry: ArraySlice<UInt8>, type: UInt8) throws(GitError) -> GitFileChange {
        switch type {
        case PorcelainV2.ordinaryPrefix:
            try StatusRecordParser.ordinary(entry)
        case PorcelainV2.unmergedPrefix:
            try StatusRecordParser.unmerged(entry)
        case PorcelainV2.untrackedPrefix:
            try StatusRecordParser.pathOnly(entry, kind: .untracked, status: .untracked)
        case PorcelainV2.ignoredPrefix:
            try StatusRecordParser.pathOnly(entry, kind: .ignored, status: .ignored)
        default:
            throw .parseFailed(detail: "unknown record type")
        }
    }
}
