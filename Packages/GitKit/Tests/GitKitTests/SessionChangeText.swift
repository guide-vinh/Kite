import CoreKit

/// Compact text of session changes for test expectations: `"M a.txt"`, `"R old.txt -> new.txt"`.
enum SessionChangeText {
    static func lines(_ changes: GitSessionChanges) -> [String] {
        changes.changes.map(line)
    }

    static func line(_ change: GitSessionChange) -> String {
        let letter = switch change.kind {
        case .added: "A"
        case .modified: "M"
        case .deleted: "D"
        case .renamed: "R"
        case .copied: "C"
        case .typeChanged: "T"
        }
        guard let original = change.originalPath else {
            return "\(letter) \(change.path.displayString)"
        }
        return "\(letter) \(original.displayString) -> \(change.path.displayString)"
    }
}
