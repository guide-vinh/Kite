import Foundation

/// The one contiguous edit that turns `before` into `after`, in UTF-16 offsets (the unit of Accessibility text
/// ranges): what was removed at `offset` and what was inserted there. The shortest such edit: common prefix and
/// suffix are not part of it.
public struct EditorTextChange: Sendable, Equatable {
    public let offset: Int
    public let removed: String
    public let inserted: String

    public init(offset: Int, removed: String, inserted: String) {
        self.offset = offset
        self.removed = removed
        self.inserted = inserted
    }

    /// `nil` when the texts are equal.
    public static func between(_ before: String, _ after: String) -> EditorTextChange? {
        let old = Array(before.utf16)
        let new = Array(after.utf16)
        guard old != new else { return nil }
        var prefix = 0
        while prefix < old.count, prefix < new.count, old[prefix] == new[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < old.count - prefix, suffix < new.count - prefix,
              old[old.count - 1 - suffix] == new[new.count - 1 - suffix]
        {
            suffix += 1
        }
        return EditorTextChange(
            offset: prefix,
            removed: String(decoding: old[prefix ..< old.count - suffix], as: UTF16.self),
            inserted: String(decoding: new[prefix ..< new.count - suffix], as: UTF16.self)
        )
    }
}
