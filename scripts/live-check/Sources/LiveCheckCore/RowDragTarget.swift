import Foundation

/// The targets of the audit3 drag steps (`rowdrag`, `rowdrag-straight`, `dropfiles`), after ` -> `: a tree row by its
/// name, or one of the names in parentheses below. Pure: the steps resolve each to a point on screen.
public enum RowDragTarget {
    /// The Chat composer of the focused window (TREEMOVE B3a: a tree row dropped on it must carry its own file).
    public static let composer = "(composer)"
    /// The names in parentheses with a fixed meaning; `(pane n)` and `(strip n)` take an editor pane's number.
    public static let fixedNames: Set = [
        "(empty)", "(terminal)", "(editor)", "(tabs)", "(window)", composer,
    ]
    private static let numbered = ["pane", "strip"]

    /// A target the steps can resolve: a row name (no parentheses), a fixed name, or `(pane n)` / `(strip n)`, n ≥ 1.
    public static func isKnown(_ target: String) -> Bool {
        guard target.hasPrefix("(") else {
            return !target.isEmpty
        }
        if fixedNames.contains(target) {
            return true
        }
        let parts = target.trimmingCharacters(in: CharacterSet(charactersIn: "()")).split(separator: " ")
        guard target.hasSuffix(")"), parts.count == 2, numbered.contains(String(parts[0])), let number = Int(parts[1])
        else { return false }
        return number >= 1
    }

    /// The target of a drag step's line (`nil`: not a drag step).
    public static func target(ofStep line: String) -> String? {
        let verbs = ["rowdrag ", "rowdrag-straight ", "dropfiles "]
        guard verbs.contains(where: line.hasPrefix), let range = line.range(of: " -> ") else {
            return nil
        }
        return String(line[range.upperBound...])
    }
}
