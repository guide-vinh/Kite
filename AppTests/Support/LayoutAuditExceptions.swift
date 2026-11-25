import Foundation

/// A known layout finding the user has reviewed and accepted, with the reason. `LayoutAudit.expectNoFindings` records
/// an issue for every finding that no entry of `LayoutAuditException.all` matches. Never add an entry without a reason;
/// the list is reviewed by the user (brief RV1 item 1).
struct LayoutAuditException: Equatable, Sendable {
    /// The snapshot names it applies to: `*` matches any run of characters (`git-commit-*-dark`), otherwise exact.
    let snapshotPattern: String
    let kind: LayoutFinding.Kind
    /// A part of the finding's label (case sensitive); empty matches any label.
    let labelSubstring: String
    /// Why the finding is accepted (shown in the review of this list).
    let reason: String

    /// The accepted findings: the RV1-P4 triage (`rv1Triage*`), each `accepted` with its reason or listed as a
    /// `realDefect` until the fix lands.
    static let all: [LayoutAuditException] = rv1TriageGit + rv1TriageTerminal + rv1TriageOther + rv1P7Triage + g9

    /// How the reason of a real defect starts: the finding is a defect, listed only so `make test` passes until the
    /// fix Peer removes the entry with the fix (brief RV1-P4 B).
    static let realDefectReasonPrefix = "RV1 real defect, fix pending: "

    /// `kind` findings whose label contains `label` in snapshots matching `pattern`, accepted for `reason`.
    static func accepted(
        _ pattern: String, _ kind: LayoutFinding.Kind, _ label: String, _ reason: String
    ) -> LayoutAuditException {
        LayoutAuditException(snapshotPattern: pattern, kind: kind, labelSubstring: label, reason: reason)
    }

    /// A real defect (`defect` says what is wrong), listed until its fix: the reason is
    /// `realDefectReasonPrefix` + `defect`.
    static func realDefect(
        _ pattern: String, _ kind: LayoutFinding.Kind, _ label: String, _ defect: String
    ) -> LayoutAuditException {
        accepted(pattern, kind, label, realDefectReasonPrefix + defect)
    }

    func matches(_ finding: LayoutFinding, snapshot name: String) -> Bool {
        finding.kind == kind
            && (labelSubstring.isEmpty || finding.label.contains(labelSubstring))
            && Self.wildcardMatch(snapshotPattern[...], name[...])
    }

    /// `pattern` (with `*` for any run of characters) matches all of `text`.
    private static func wildcardMatch(_ pattern: Substring, _ text: Substring) -> Bool {
        guard let first = pattern.first else {
            return text.isEmpty
        }
        if first == "*" {
            var suffix = text
            while !wildcardMatch(pattern.dropFirst(), suffix) {
                guard !suffix.isEmpty else {
                    return false
                }
                suffix = suffix.dropFirst()
            }
            return true
        }
        guard let head = text.first, head == first else {
            return false
        }
        return wildcardMatch(pattern.dropFirst(), text.dropFirst())
    }
}
