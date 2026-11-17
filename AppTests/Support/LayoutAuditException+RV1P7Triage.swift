import Foundation

/// RV1-P7 triage: the findings the line-count rule (RV1-P7 rule 1, `SwiftUITextMetrics.fits`) adds to the census
/// (reduced matrix of every suite, full matrix of the Git and window suites), each judged from its render. Before the
/// rule each passed only because a hypothesis of more lines of a smaller font "held" it; none is clipped in its render.
/// They share three causes the size-only metrics cannot see: one element that joins texts drawn in two fonts, text in
/// a monospaced font, and a frame taller than its text.
extension LayoutAuditException {
    static let rv1P7Triage: [LayoutAuditException] = [
        // BranchMinimumWindowSnapshotTests
        .accepted("min-*refused-*", .truncated, "Packages/EditorKit/Sources", RV1P7Reason.conflictRow),
        // GitCommitSnapshotTests
        .accepted("identity-hint-*", .truncated, "Author identity unknown", RV1P7Reason.gitOutput),
        .accepted("hook-short-*", .truncated, "commit-msg: subject must be", RV1P7Reason.gitOutput),
        // CommandHistorySnapshotTests
        .accepted("p2-history-recordingOff-*", .truncated, "Recording is off.", RV1P7Reason.historyNotice),
        .accepted("p2-history-recordingOff-*", .truncated, "Đang tắt ghi lệnh.", RV1P7Reason.historyNotice),
        // EditorPreviewSnapshotTests
        .accepted("e44b-markdown-*", .truncated, "Open a folder with ⌘O", RV1P7Reason.markdownKey),
        .accepted("e44b-markdown-*", .truncated, "let greeting = ", RV1P7Reason.markdownCode),
        // ReadabilitySnapshotTests, TextSizeSnapshotTests, WelcomeSnapshotTests
        .accepted("f-welcome-*", .truncated, ", Folder not found", RV1P7Reason.welcomeRow),
        .accepted("ts-welcome-*", .truncated, ", Folder not found", RV1P7Reason.welcomeRow),
        .accepted("fgD-welcome-*", .truncated, ", Folder not found", RV1P7Reason.welcomeRow),
        .accepted("fgE-welcome-*", .truncated, ", Folder not found", RV1P7Reason.welcomeRow),
        // TextSizeSnapshotTests
        .accepted("ts-find-in-files-*", .truncated, "/// The workspace", RV1P7Reason.findPreview),
    ]

    /// The reasons of `rv1P7Triage`, one per decision.
    enum RV1P7Reason {
        static let conflictRow = """
        Branch switch refused card: each conflict row is one accessibility element joining the file name (body \
        size) and its folder (smaller, secondary); the label is measured whole in the name's font. The render \
        shows every name and folder in full (min-refused crop)
        """
        static let gitOutput = """
        Commit failure card: git's output is monospaced text in a scroll view; the metrics measure it in the \
        proportional system font at the size its visible frame implies. The render shows the output wrapped in \
        full within its box (identity-hint, hook-short crops)
        """
        static let historyNotice = """
        Command History notice row: the label's frame is the notice row (icon, padding), taller than its one \
        line of text, so the only one-line hypothesis is a font far too large. The render shows the sentence on \
        one line with room to spare (p2-history-recordingOff crop)
        """
        static let markdownKey = """
        Markdown preview list item: the text is body size and its key glyphs (⌘O) are drawn in a smaller font; \
        one element, measured in one font. The render shows the item in full (e44b-markdown crop)
        """
        static let markdownCode = """
        Markdown preview code block: monospaced text measured in the proportional system font; the block is drawn \
        in full in the render (e44b-markdown crop)
        """
        static let welcomeRow = """
        Welcome recent-project row for a missing folder: one combined accessibility element (name, status) whose \
        frame holds the avatar and two lines in two fonts (as A3); name and status are drawn in full in the render
        """
        static let findPreview = """
        Find in Files preview at Large: one accessibility element holds every preview line (line numbers and \
        code, as A4); measured as one text it cannot fit. The preview lines are drawn as designed in the render
        """
    }
}
