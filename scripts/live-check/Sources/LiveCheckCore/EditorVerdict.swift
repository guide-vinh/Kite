import Foundation

/// The facts one editor-group check established, and the parts only a person can judge. Any failed fact fails the
/// check; otherwise named person parts make it "needs a person" (the automated facts are still listed); otherwise it
/// passes. A check that established nothing fails: an empty verdict is never a pass.
public struct EditorVerdict: Sendable, Equatable {
    public private(set) var passed: [String] = []
    public private(set) var failed: [String] = []
    public private(set) var personParts: [String] = []
    /// Values reported for a person (e.g. for a catalog manual part), neither checked facts nor person parts.
    public private(set) var notes: [String] = []

    public init() {}

    /// Records `fact` as checked; returns `condition` so a check can stop when a later step depends on it.
    @discardableResult
    public mutating func expect(_ condition: Bool, _ fact: String) -> Bool {
        if condition {
            passed.append(fact)
        } else {
            failed.append(fact)
        }
        return condition
    }

    /// Something not observable by Accessibility (drawing, hover with the real mouse, sound): reported, never passed.
    public mutating func needsPerson(_ part: String) {
        personParts.append(part)
    }

    /// Records a value that is reported but not judged; it does not count as a checked fact.
    public mutating func note(_ text: String) {
        notes.append(text)
    }

    public var outcome: CheckOutcome {
        let noted = notes.isEmpty ? "" : " | noted: " + notes.joined(separator: "; ")
        let checked = (passed.isEmpty ? "" : "checked: " + passed.joined(separator: "; ")) + noted
        if !failed.isEmpty {
            let failures = "not as expected: " + failed.joined(separator: "; ")
            return .fail(checked.isEmpty ? failures : failures + " | " + checked)
        }
        if passed.isEmpty {
            return .fail("nothing was checked" + noted)
        }
        if !personParts.isEmpty {
            return .needsPerson(checked + " | needs a person: " + personParts.joined(separator: "; "))
        }
        return .pass(checked)
    }
}
