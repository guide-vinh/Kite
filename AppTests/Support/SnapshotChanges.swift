import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI

/// The Changes sample for snapshots: a merge in progress with every badge kind, and a test-only selected row
/// (change rows are not selectable in the app).
@MainActor
enum SnapshotChanges {
    static let selectedRowSize = NSSize(width: Layout.sidebarDefaultWidth, height: 240)

    static func status(root: URL) -> GitRepositoryStatus {
        GitStatusFactory.status(
            aheadBehind: GitAheadBehind(ahead: 2, behind: 1),
            changes: [
                GitStatusFactory.change("App/Views/Badge.swift", index: .added),
                GitStatusFactory.change("App/Views/Sidebar.swift", index: .modified),
                GitStatusFactory.change(
                    "App/Logger.swift", index: .renamed, kind: .renamedOrCopied, originalPath: "App/Log.swift"
                ),
                GitStatusFactory.change(
                    "App/Copy.swift", index: .copied, kind: .renamedOrCopied, originalPath: "App/Original.swift"
                ),
                GitStatusFactory.change("Packages/GitKit/GitStatus.swift", worktree: .modified),
                GitStatusFactory.change("App/Views/OldTree.swift", worktree: .deleted),
                GitStatusFactory.change("README.md", worktree: .typeChanged),
                GitStatusFactory.change("docs/DECISIONS.md", worktree: .untracked, kind: .untracked),
                GitStatusFactory.change(
                    "project.yml", index: .updatedButUnmerged, worktree: .updatedButUnmerged, kind: .unmerged
                ),
            ],
            operation: .merging,
            root: root
        )
    }

    /// Renders change rows with one row in the selected state, light and dark. The offscreen renderer cannot draw
    /// the native sidebar selection (it comes out black), so the accent fill is drawn here and the row gets the
    /// same `backgroundProminence` / white foreground that `List` gives a selected row: this shows the row's own
    /// selected styling (white glyphs, `StatusBadgeOnSelection` badge), not AppKit's selection.
    static func renderSelectedRow(status: GitRepositoryStatus, in directory: URL) async throws {
        let rows = Array(GitStatusPresentation(status: status).sections.flatMap(\.rows).prefix(6))
        let selectedID = rows.first { $0.status == .modified && $0.directory.hasPrefix("Packages") }?.id
        let icons = FileIconStore(provider: WorkspaceFileIconProvider())
        for (name, appearance) in SnapshotRenderer.appearances {
            let content = VStack(spacing: 0) {
                ForEach(rows) { row in
                    selectableRow(row, isSelected: row.id == selectedID, icons: icons)
                }
                Spacer(minLength: 0)
            }
            .padding(Layout.spacingMedium)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).contentBackground)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: selectedRowSize)
            try await SnapshotRenderer.render(window, name: "changes-selected-row", appearance: name, in: directory)
            window.close()
        }
    }

    @ViewBuilder private static func selectableRow(
        _ row: GitChangeRow,
        isSelected: Bool,
        icons: FileIconStore
    ) -> some View {
        if isSelected {
            GitChangeRowView(row: row, icons: icons)
                .padding(.horizontal, Layout.spacingMedium)
                .foregroundStyle(Palette(theme: AppSettings.appTheme.defaultValue).onSelection)
                .background(
                    Color(nsColor: .selectedContentBackgroundColor),
                    in: RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                )
                .environment(\.backgroundProminence, .increased)
        } else {
            GitChangeRowView(row: row, icons: icons)
                .padding(.horizontal, Layout.spacingMedium)
        }
    }
}
