/// Editor-group checks (Peer 4 of LC1): E F J K (branch line, amend, ⌘W in the commit field, appearance) and S–Z
/// (editor essentials, Markdown preview, image viewer). Each opens its fixture project, restores what it changed and
/// closes the project again (`EditorDriver.session`).
@MainActor
enum EditorGroup {
    static func checks() -> [any Check] {
        [
            EditorBranchLineCheck(),
            EditorAmendNarrowCheck(),
            EditorCommandWCheck(),
            EditorAppearanceCheck(),
            EditorBracketsCheck(),
            EditorSoftWrapCheck(),
            EditorWhitespaceCheck(),
            EditorMultiCaretCheck(),
            EditorFoldingCheck(),
            EditorSaveCleanupCheck(),
            EditorMarkdownPreviewCheck(),
            EditorImageViewerCheck(),
        ]
    }
}
