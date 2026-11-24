import Foundation

/// RV1-P4 triage of every other snapshot suite.
/// Every finding the census of the checks after RV1-P4 still reports (reduced matrix of every suite, full
/// matrix of the Git and window suites), judged from its render.
/// `accepted`: the finding is not a defect a person sees, with the reason; `realDefect`: a defect the fix Peer
/// removes together with its entry.
extension LayoutAuditException {
    static let rv1TriageOther: [LayoutAuditException] = [
        // FindInFilesPopupSnapshotTests
        .accepted(
            "k-fif-popup-min-*", .contrast, "var body: some View {",
            RV1Reason.a4
        ),
        // FloatingGlassRowsSnapshotTests
        .accepted(
            "fgC-rail-*", .truncated, "feature/project-rail · 3 changed",
            RV1Reason.a1
        ),
        // KiteSkySnapshotTests
        .accepted(
            "h-welcome-*", .contrast, "Folder not found",
            RV1Reason.a3
        ),
        // ReadabilitySnapshotTests
        .accepted(
            "f-welcome-*", .contrast, "Folder not found",
            RV1Reason.a3
        ),
        // TextSizeSnapshotTests
        .accepted(
            "ts-welcome-*", .contrast, "Folder not found",
            RV1Reason.a3
        ),
        // WelcomeSnapshotTests
        .accepted(
            "fgD-welcome-*", .contrast, "Folder not found",
            RV1Reason.a3
        ),
        .accepted(
            "fgD-welcome-*", .contrast, "Không tìm thấy thư mục",
            RV1Reason.a3Vietnamese
        ),
        .accepted(
            "fgE-welcome-*", .contrast, "Folder not found",
            RV1Reason.a3
        ),
    ]
}
