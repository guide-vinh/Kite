import Foundation

/// Interim entries of `LayoutAuditException.all` for the terminal suites, New AI Session and Command History: every
/// finding of the
/// RV1-P3 census (reduced matrix, audit mode), grouped by snapshot pattern, check and label. Each waits for
/// RV1-P4 to replace it with a fix or a real reason; none is a decision that the finding is acceptable.
extension LayoutAuditException {
    static let rv1TriageTerminal: [LayoutAuditException] = [
        // AISessionSnapshotTests
        triagePending("ai-*", .overlap, "Running, zsh — tab 1, Close Tab"),
        triagePending("ai-general-*", .contrast, "Default agent"),
        triagePending("ai-notice-*d-extraLarge-vi-dark", .overlap, "Đang chạy, zsh — tab 1, Đóng tab"),
        triagePending("ai-notice-*d-extraLarge-vi-dark", .overlap, "Đóng"),
        triagePending("ai-notice-*d-medium-en-light", .overlap, "Dismiss"),
        triagePending(
            "ai-notice-invalid-medium-en-light",
            .truncated,
            "The AI session command cannot contain line breaks, tabs or o"
        ),
        triagePending(
            "ai-notice-not-found-medium-en-light",
            .truncated,
            "“claude” was not found in your login shell. Install it, or c"
        ),
        triagePending("ai-strip-busy-*", .overlap, "Running, zsh — tab 4, Close Tab"),
        // CommandHistorySnapshotTests
        triagePending("p2-history-*", .outside, ""),
        triagePending(
            "p2-history-*-extraLarge-vi-dark",
            .outside,
            "Bắt đầu lệnh bằng dấu cách để không lưu vào lịch sử."
        ),
        triagePending("p2-history-*-extraLarge-vi-dark", .outside, "Xoá lịch sử…"),
        triagePending("p2-history-*-extraLarge-vi-dark", .overlap, "Đang chạy, zsh, Đóng tab"),
        triagePending("p2-history-*-small-en-light", .overlap, "Running, zsh, Close Tab"),
        triagePending("p2-history-filtered-*", .outside, "git"),
        // TerminalAgentPickerSnapshotTests
        triagePending("agent-general-extraLarge-vi-dark", .contrast, "Hiện tệp ẩn"),
        triagePending("agent-strip-*", .overlap, "Running, zsh, Close Tab"),
        // TerminalBellSnapshotTests
        triagePending("bell-KiteSky-*", .overlap, "Running, zsh — flashing, Close Tab"),
        triagePending("bell-KiteSky-*", .overlap, "Running, zsh, Close Tab"),
        // TerminalMaximizeSnapshotTests
        triagePending("max-*", .overlap, "Running, zsh — lumen-notes, Close Tab"),
        triagePending("max-*-extraLarge-vi-dark", .overlap, "Đang chạy, zsh — lumen-notes, Đóng tab"),
        // TerminalPillFitSnapshotTests
        triagePending("fit-strip-extraLarge-vi-dark", .overlap, "Đang chạy, zsh — Kite, Đóng tab"),
        triagePending("fit-strip-small-en-light", .overlap, "Running, zsh — Kite, Close Tab"),
        // TerminalPolishSnapshotTests
        triagePending("t-*", .overlap, "Running, claude — Kite, Close Tab"),
        // TerminalReadingSnapshotTests
        triagePending("read-*-extraLarge-vi-dark", .overlap, "Đang chạy, zsh — lumen-notes, Đóng tab"),
        triagePending("read-*-medium-en-light", .overlap, "Running, zsh — lumen-notes, Close Tab"),
        // TerminalScrollbackRestoreSnapshotTests
        triagePending("p5-restored-tab-medium-en-light", .overlap, "Running, zsh — lumen-notes, Close Tab"),
        triagePending("p5-restored-tab-medium-vi-dark", .overlap, "Đang chạy, zsh — lumen-notes, Đóng tab"),
        // TerminalSnapshotTests
        triagePending("terminal-error-*", .overlap, "Terminal, Close Tab"),
        triagePending("terminal-exited-*", .overlap, "Exited, zsh, Close Tab"),
        triagePending("terminal-exited-*", .truncated, "Process exited with code 1."),
        triagePending("terminal-fallback-*", .overlap, "Dismiss"),
        triagePending("terminal-fallback-*", .overlap, "Running, zsh, Close Tab"),
        triagePending(
            "terminal-fallback-*",
            .truncated,
            "Your login shell environment could not be loaded, so the ter"
        ),
        // TerminalTabRenameSnapshotTests
        triagePending("p-tabs-rename-extraLarge-vi-dark", .outside, "Gói"),
        triagePending(
            "p-tabs-rename-extraLarge-vi-dark",
            .overlap,
            "Đang chạy, máy chủ phát triển, zsh — Gói, Đóng tab"
        ),
        triagePending("p-tabs-rename-extraLarge-vi-dark", .overlap, "Đang chạy, Đóng tab"),
        triagePending("p-tabs-rename-medium-en-light", .outside, "Sources"),
        triagePending("p-tabs-rename-medium-en-light", .overlap, "Running, Close Tab"),
        triagePending("p-tabs-rename-medium-en-light", .overlap, "Running, server, zsh — Sources, Close Tab"),
        // TerminalTabStripSnapshotTests
        triagePending("p-tabs-*", .overlap, "Running, zsh — tab 1, Close Tab"),
        // TerminalTabsRestoreSnapshotTests
        triagePending("p-restore-strip-extraLarge-vi-dark", .overlap, "Đang chạy, nhật ký, zsh — kite, Đóng tab"),
        triagePending("p-restore-strip-medium-en-light", .overlap, "Running, logs, zsh — kite, Close Tab"),
    ]
}
