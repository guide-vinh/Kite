import Foundation

/// Interim entries of `LayoutAuditException.all` for every other snapshot suite: every finding of the
/// RV1-P3 census (reduced matrix, audit mode), grouped by snapshot pattern, check and label. Each waits for
/// RV1-P4 to replace it with a fix or a real reason; none is a decision that the finding is acceptable.
extension LayoutAuditException {
    static let rv1TriageOther: [LayoutAuditException] = [
        // ColourSnapshotTests
        triagePending("r3-tree-selected-row-*", .contrast, "project.yml"),
        triagePending("r3-tree-selected-row-*", .truncated, "CoreKit"),
        triagePending("r3-tree-selected-row-*", .truncated, "GitKit"),
        triagePending("r3-tree-selected-row-*", .truncated, "Packages"),
        triagePending("r3-tree-selected-row-light", .contrast, "README.md"),
        // CompactHeaderSnapshotTests
        triagePending("h21-*", .overlap, "Running, zsh — Kite, Close Tab"),
        // EditorEmptyStateSnapshotTests
        triagePending("f12-*", .overlap, "Running, zsh, Close Tab"),
        triagePending("f12-minimum-banner-*", .overlap, "Dismiss"),
        triagePending("f12-minimum-banner-*", .overlap, "Retry"),
        triagePending(
            "f12-minimum-banner-medium-light",
            .truncated,
            "Changes in “⁠/⁠D⁠e⁠v⁠e⁠l⁠o⁠p⁠e⁠r⁠/⁠K⁠i⁠t⁠e⁠” can’t be watche"
        ),
        // EditorPreviewSnapshotTests
        triagePending("e44b-image-*-medium-en-light", .truncated, "640 × 400 pixels, 48 kB"),
        triagePending("e44b-image-zoom-medium-en-light", .truncated, "200%"),
        triagePending(
            "e44b-markdown-min-extraLarge-vi-dark",
            .contrast,
            "let greeting = \"Hello, Kite\"\nprint(greeting)"
        ),
        triagePending("e44b-markdown-wide-medium-en-light", .overlap, "the setup guide"),
        // EditorSnapshotTests
        triagePending("ed-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("ed-binary-light", .truncated, "48 kB"),
        triagePending("ed-binary-light", .truncated, "Binary file — not shown in the editor"),
        triagePending("ed-dirty-banner-*", .truncated, "This file changed on disk."),
        // EditorTabsSnapshotTests
        triagePending("et-*", .overlap, "Running, zsh — Kite, Close Tab"),
        // EditorTypingSnapshotTests
        triagePending("e44a-softwrap-min-*", .overlap, "Running, zsh — Kite, Close Tab"),
        // FileActionsSnapshotTests
        triagePending("cm-sheet-*", .truncated, "In “Sources”"),
        triagePending("cm-sheet-*", .truncated, "Rename “main.swift”"),
        // FindInFilesPopupSnapshotTests
        triagePending("k-fif-popup-*", .contrast, "3, /// The workspace: the sidebar, the editor and the termin"),
        triagePending("k-fif-popup-*", .contrast, "Open file"),
        triagePending("k-fif-popup-*", .contrast, "Open folder"),
        triagePending("k-fif-popup-*", .contrast, "Search everywhere"),
        triagePending("k-fif-popup-*", .outside, "*.swift"),
        triagePending("k-fif-popup-*", .outside, "*Tests.swift"),
        triagePending("k-fif-popup-*", .outside, "viewModel"),
        triagePending("k-fif-popup-*", .overlap, "Running, zsh, Close Tab"),
        triagePending("k-fif-popup-*", .truncated, "App/Views"),
        triagePending("k-fif-popup-*", .truncated, "Line 9"),
        triagePending("k-fif-popup-*", .truncated, "Matches: 11 · Files: 4"),
        triagePending("k-fif-popup-*", .truncated, "WorkspaceView.swift"),
        triagePending("k-fif-popup-min-*", .contrast, "6, 7,     var body: some View {, 8,         HSplitView {, 9,"),
        triagePending("k-fif-popup-min-*", .contrast, "No file open"),
        // FloatingGlassChipsSnapshotTests
        triagePending("fgB-window-kiteSky-*", .overlap, "Running, claude — Kite, Close Tab"),
        // FloatingGlassRowsSnapshotTests
        triagePending("fgC-chips-kiteSky-*", .truncated, "hover"),
        triagePending("fgC-chips-kiteSky-*", .truncated, "pressed"),
        triagePending("fgC-chips-kiteSky-*", .truncated, "rest"),
        triagePending("fgC-chips-kiteSky-*", .truncated, "selected"),
        triagePending("fgC-rail-kiteSky-*", .truncated, "feature/project-rail · 3 changed"),
        triagePending("fgC-rows-kiteSky-*", .truncated, "CoreKit"),
        triagePending("fgC-rows-kiteSky-*", .truncated, "Packages"),
        // FontSizeSnapshotTests
        triagePending("fs-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("fs-workspace-large-min-vi-*", .overlap, "Đang chạy, zsh — Kite, Đóng tab"),
        // GetInfoSnapshotTests
        triagePending("f-getinfo-long-name-*", .truncated, "18 kB"),
        // KiteSkySnapshotTests
        triagePending("h-*", .overlap, "Running, claude — Kite, Close Tab"),
        triagePending("h-welcome-*", .contrast, "old-prototype, Folder not found"),
        // MinimumWindowSnapshotTests
        triagePending("mw-*", .overlap, "Thử lại"),
        triagePending("mw-*", .overlap, "Đang chạy, zsh — Kite, Đóng tab"),
        triagePending("mw-*", .overlap, "Đóng"),
        triagePending("mw-*", .truncated, "Không thể theo dõi thay đổi trong “⁠/⁠D⁠e⁠v⁠e⁠l⁠o⁠p⁠e⁠r⁠/⁠K⁠"),
        // OpenInWindowSnapshotTests
        triagePending("general-open-in-medium-en-light", .contrast, "Default agent"),
        triagePending("open-in-window-three-projects-*", .overlap, "Running, zsh, Close Tab"),
        // PopupMinimumWindowSnapshotTests
        triagePending("popup-min-*-dark", .outside, ""),
        triagePending("popup-min-quickopen-medium-dark", .overlap, "Sample2.swift, in Sources"),
        triagePending("popup-min-se-*", .outside, "s"),
        triagePending("popup-min-se-*", .overlap, "Show hidden files, in General"),
        triagePending("popup-min-se-*", .overlap, "Sidebar text size (relative), in Appearance"),
        triagePending("popup-min-se-*", .overlap, "Size, in Terminal"),
        // ProjectRailSnapshotTests
        triagePending("rail-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("rail-popover-*", .truncated, "Terminal running"),
        triagePending("rail-popover-active-*", .truncated, "12 uncommitted changes"),
        triagePending("rail-popover-active-*", .truncated, "Claude running"),
        triagePending("rail-popover-active-*", .truncated, "Current project"),
        triagePending("rail-popover-active-*", .truncated, "feature/project-rail"),
        triagePending("rail-popover-other-*", .truncated, "3 uncommitted changes"),
        triagePending("rail-popover-other-*", .truncated, "Click to switch"),
        triagePending("rail-popover-other-*", .truncated, "main"),
        // ProjectSwitcherSnapshotTests
        triagePending("switcher-*", .contrast, "No file open"),
        triagePending("switcher-*", .contrast, "Open folder"),
        triagePending("switcher-*", .contrast, "Pick a file in the sidebar, or open one by name."),
        triagePending("switcher-*", .outside, ""),
        triagePending("switcher-*", .overlap, "Running, zsh, Close Tab"),
        triagePending("switcher-filtered-*", .outside, "kit"),
        triagePending("switcher-min-*", .overlap, "kite-docs, recent project, /Developer/Archive/kite-docs"),
        triagePending("switcher-min-*", .overlap, "swift-collections, recent project, /Developer/Archive/swift-"),
        triagePending(
            "switcher-min-extraLarge-dark",
            .overlap,
            "harbor-lights, recent project, /Developer/Archive/harbor-lig"
        ),
        triagePending("switcher-min-medium-light", .overlap, "Kite"),
        triagePending("switcher-nomatches-*", .outside, "zzzz"),
        triagePending("switcher-nomatches-extraLarge-kiteSky-dark", .contrast, "Open file"),
        triagePending("switcher-nomatches-extraLarge-kiteSky-dark", .contrast, "Search everywhere"),
        triagePending("switcher-nomatches-medium-kiteSky-light", .truncated, "No matches"),
        triagePending("switcher-vi-footer-extraLarge-kiteSky-*", .overlap, "Đang chạy, zsh, Đóng tab"),
        // ProjectWindowLayoutEvidenceTests
        triagePending("pwl-*", .overlap, "Running, zsh, Close Tab"),
        // R6WorkspaceSnapshotTests
        triagePending("r6ws-kiteSky-*", .overlap, "Running, claude — Kite, Close Tab"),
        // ReadabilitySnapshotTests
        triagePending("f-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("f-welcome-*", .contrast, "Prototype, Folder not found"),
        triagePending("f-workspace-files-*", .truncated, "18 kB"),
        triagePending("f-workspace-files-*", .truncated, "Binary file — not shown in the editor"),
        // Round3SnapshotTests
        triagePending("fgR3-focus-ring-general-*", .contrast, "Default agent"),
        triagePending("fgR3-workspace-letters-claude-kiteSky-*", .overlap, "Claude running, zsh — Kite, Close Tab"),
        // SearchEverywhereSnapshotTests
        triagePending("k-se-a*", .contrast, "No file open"),
        triagePending("k-se-a*", .overlap, "Running, zsh, Close Tab"),
        triagePending("k-se-actions-*", .outside, "find"),
        triagePending("k-se-all-*", .outside, "view"),
        // SearchSnapshotTests
        triagePending("s-*", .contrast, "No file open"),
        triagePending("s-*", .overlap, "Running, zsh, Close Tab"),
        triagePending("s-find-*", .contrast, "1, public struct CodeEditorView: NSViewRepresentable {, 2,  "),
        triagePending("s-find-*", .contrast, "First 3 matches in this file"),
        triagePending("s-find-*", .contrast, "Pick a file in the sidebar, or open one by name."),
        triagePending("s-find-*", .outside, "View"),
        triagePending("s-find-*", .truncated, "CodeEditorView.swift"),
        triagePending("s-find-*", .truncated, "First 3 matches in this file"),
        triagePending("s-find-*", .truncated, "Line 1"),
        triagePending("s-find-*", .truncated, "Packages/EditorKit/Sources/EditorKit"),
        triagePending("s-find-*", .truncated, "Showing first 8 results"),
        triagePending("s-find-regex-error-*", .outside, "("),
        triagePending("s-find-regex-error-*", .truncated, "The regular expression is not valid."),
        triagePending("s-quickopen-*", .outside, "view"),
        // SelectionSnapshotTests
        triagePending("f-selection-tree-*", .overlap, "Running, zsh, Close Tab"),
        // SettingsSnapshotTests
        triagePending("fgD-settings-general-*", .contrast, "Default agent"),
        triagePending("fgD-settings-general-*", .contrast, "Tác tử mặc định"),
        // ShellSnapshotTests
        triagePending("shell-kiteSky-*", .overlap, "Running, claude — Kite, Close Tab"),
        // TextSizeSnapshotTests
        triagePending("ts-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("ts-*", .overlap, "Running, zsh, Close Tab"),
        triagePending("ts-find-in-files-*", .contrast, "3, /// The workspace: the sidebar, the editor and the termin"),
        triagePending("ts-find-in-files-*", .contrast, "Open file"),
        triagePending("ts-find-in-files-*", .contrast, "Open folder"),
        triagePending("ts-find-in-files-*", .contrast, "Search everywhere"),
        triagePending("ts-find-in-files-*", .outside, "*.swift"),
        triagePending("ts-find-in-files-*", .outside, "*Tests.swift"),
        triagePending("ts-find-in-files-*", .outside, "viewModel"),
        triagePending("ts-find-in-files-medium-*", .truncated, "App/Views"),
        triagePending("ts-find-in-files-medium-*", .truncated, "Line 9"),
        triagePending("ts-find-in-files-medium-*", .truncated, "Matches: 11 · Files: 4"),
        triagePending("ts-find-in-files-medium-*", .truncated, "WorkspaceView.swift"),
        triagePending(
            "ts-find-in-files-small-*",
            .contrast,
            "2, 3, /// The workspace: the sidebar, the editor and the ter"
        ),
        triagePending("ts-search-everywhere-*", .contrast, "No file open"),
        triagePending("ts-search-everywhere-*", .contrast, "Pick a file in the sidebar, or open one by name."),
        triagePending("ts-search-everywhere-*", .outside, "view"),
        triagePending("ts-settings-keymap-extraLarge-*", .contrast, "Find Next, ⌘G"),
        triagePending("ts-settings-keymap-extraLarge-*", .contrast, "Find Previous, ⇧⌘G"),
        triagePending("ts-welcome-*", .contrast, "api-gateway, Folder not found"),
        // ThemesOverviewSnapshotTests
        triagePending("themes-overview-*", .overlap, "Running, claude — Kite, Close Tab"),
        // ToolWindowsSnapshotTests
        triagePending("k-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("k-goto-line-*", .outside, "42"),
        triagePending("k-goto-line-*", .truncated, "Line 42 is past the end. Return goes to the last line, 34."),
        triagePending("k-recent-files-*", .outside, ""),
        // WatchFailureBannerSnapshotTests
        triagePending("watch-banner-en-light", .overlap, "Dismiss"),
        triagePending("watch-banner-en-light", .overlap, "Retry"),
        triagePending("watch-banner-en-light", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending(
            "watch-banner-en-light",
            .truncated,
            "Changes in “⁠/⁠D⁠e⁠v⁠e⁠l⁠o⁠p⁠e⁠r⁠/⁠K⁠i⁠t⁠e⁠” can’t be watche"
        ),
        triagePending("watch-banner-vi-dark", .overlap, "Thử lại"),
        triagePending("watch-banner-vi-dark", .overlap, "Đang chạy, zsh — Kite, Đóng tab"),
        triagePending("watch-banner-vi-dark", .overlap, "Đóng"),
        triagePending(
            "watch-banner-vi-dark",
            .truncated,
            "Không thể theo dõi thay đổi trong “⁠/⁠D⁠e⁠v⁠e⁠l⁠o⁠p⁠e⁠r⁠/⁠K⁠"
        ),
        // WebsiteSnapshotTests
        triagePending("ai-hero-started-*", .overlap, "Running, aide — Quillnote, Close Tab"),
        triagePending("ai-hero-strip-*", .overlap, "Running, zsh — Quillnote, Close Tab"),
        triagePending("hero-window-*", .overlap, "Running, zsh — Quillnote, Close Tab"),
        // WelcomeSnapshotTests
        triagePending("fgD-welcome-kiteSky-*", .contrast, "api-gateway, Folder not found"),
        triagePending("fgD-welcome-kiteSky-*", .contrast, "api-gateway, Không tìm thấy thư mục"),
        triagePending("fgE-welcome-kiteSky-*", .contrast, "api-gateway, Folder not found"),
        // WorkspaceContentSnapshotTests
        triagePending("content-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("content-terminal-*", .overlap, "Running, claude — Kite, Close Tab"),
        // WorkspaceWindowSnapshotTests
        triagePending("changes-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("error-banner-*", .overlap, "Dismiss"),
        triagePending("error-banner-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("error-banner-*", .truncated, "Git command failed (exit code 128)."),
        triagePending("non-repo-*", .overlap, "Running, zsh — Kite, Close Tab"),
        triagePending("workspace-*", .overlap, "Running, zsh — Kite, Close Tab"),
    ]
}
