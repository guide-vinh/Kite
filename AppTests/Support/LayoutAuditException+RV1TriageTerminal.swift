import Foundation

/// RV1-P4 triage of the terminal suites, New AI Session and Command History.
/// Every finding the census of the checks after RV1-P4 still reports (reduced matrix of every suite, full
/// matrix of the Git and window suites), judged from its render.
/// `accepted`: the finding is not a defect a person sees, with the reason; `realDefect`: a defect the fix Peer
/// removes together with its entry.
extension LayoutAuditException {
    /// Empty: R1 (Command History footer below the window) was fixed by RV1-P5, which removed its entry.
    static let rv1TriageTerminal: [LayoutAuditException] = []
}
