import SwiftUI

/// Main area, under the main column's top row (the editor tab strip, see `WorkspaceView`): the active tab (the editor
/// for a text file; Get Info with a notice for a binary, too large or missing file); without an active tab the
/// selection's Get Info (a folder) or the project summary.
///
/// The editor is identified by its tab (`.id`), so switching tabs builds the editor for the new tab's buffer and the
/// old one stores its selection and scroll position in its buffer (EditorKit's `EditorViewState`). The editor reports
/// keyboard focus per tab (⌘W, Show Next / Previous Tab) and handles ⌃Tab / ⌃⇧Tab and Delete Line's key itself.
struct WorkspaceMainView: View {
    let viewModel: WorkspaceViewModel

    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        if let tab = viewModel.editorTabs.activeTab {
            tabContent(tab)
        } else {
            details(showsSummary: true)
        }
    }

    @ViewBuilder private func tabContent(_ tab: EditorTab) -> some View {
        if let document = tab.editor.document {
            let tabs = viewModel.editorTabs
            let id = tab.id
            EditorPaneView(
                document: document,
                editor: tab.editor,
                keyCommands: EditorTabKeyCommands.commands(for: tabs, keymap: keymap)
                    + EditorLineKeyCommands.commands(for: document.buffer, keymap: keymap)
            ) { isFocused in
                tabs.updateEditorFocus(tabID: id, isFocused: isFocused)
            }
            .id(tab.id)
        } else if let notice = tab.editor.notice {
            VStack(spacing: 0) {
                BannerView(style: .notice(palette), message: Text(verbatim: notice.message()))
                details(showsSummary: false)
            }
        } else {
            details(showsSummary: true) // Still loading (a restored tab's first activation).
        }
    }

    /// The selection's Get Info; without one, the project summary, or nothing under a notice (a missing file).
    @ViewBuilder private func details(showsSummary: Bool) -> some View {
        switch viewModel.detail.content {
        case .none:
            if showsSummary {
                ProjectSummaryView(project: viewModel.project, icons: viewModel.icons)
            } else {
                Spacer() // A missing file: the notice only.
            }
        case let .item(detail):
            FileDetailView(detail: detail, icons: viewModel.icons)
        }
    }
}
