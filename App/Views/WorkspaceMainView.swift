import EditorKit
import SwiftUI

/// Main area, under the main column's top row (the editor tab strip, see `WorkspaceView`): the active tab (the editor
/// for a text file, beside its preview when a Markdown tab's preview is on; the image preview for an image; Get Info
/// with a notice for a binary, too large or missing file); without an active tab the
/// selection's Get Info (a folder) or the "No file open" empty state (`EditorEmptyStateView`).
///
/// The editor is identified by its tab (`.id`), so switching tabs builds the editor for the new tab's buffer and the
/// old one stores its selection and scroll position in its buffer (EditorKit's `EditorViewState`). The editor reports
/// keyboard focus per tab (⌘W, Show Next / Previous Tab) and handles ⌃Tab / ⌃⇧Tab and Delete Line's key itself.
struct WorkspaceMainView: View {
    let viewModel: WorkspaceViewModel

    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            if let tab = viewModel.editorTabs.activeTab {
                if tab.terminal == nil {
                    tabContent(tab)
                }
            } else {
                details(showsSummary: true)
            }
            // TERMTAB: every editor-area terminal stays here while it is in the area (only the active one visible), so
            // its view is never re-hosted on a tab switch.
            EditorAreaTerminalsView(
                terminal: viewModel.terminal,
                chat: viewModel.chat,
                activeTerminalID: viewModel.editorTabs.activeTab?.terminal?.id,
                focusRequest: viewModel.editorTabs.terminalFocusRequest
            )
        }
    }

    @ViewBuilder private func tabContent(_ tab: EditorTab) -> some View {
        if let diff = tab.diff {
            DiffTabView(viewModel: viewModel, tab: tab, diff: diff)
                .id(tab.id)
        } else if let document = tab.editor.document {
            if document.language == .markdown {
                MarkdownSplitView(preview: tab.markdownPreview) {
                    editorPane(document, of: tab)
                }
                .id(tab.id)
            } else {
                editorPane(document, of: tab)
                    .id(tab.id)
            }
        } else if let image = tab.editor.image {
            ImagePreviewView(image: image)
                .id(tab.id)
        } else if let notice = tab.editor.notice {
            VStack(spacing: 0) {
                BannerView(
                    style: .notice(palette),
                    message: Text(verbatim: notice.message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)),
                    action: revealAction(for: notice, of: tab)
                )
                details(showsSummary: false)
            }
        } else {
            details(showsSummary: false) // Still loading (a restored tab's first activation): no "No file open".
        }
    }

    /// Reveal in Finder on the undecodable-image notice (AUDIT3 IM2), so the damaged file can be found and replaced.
    private func revealAction(for notice: EditorNotice, of tab: EditorTab) -> LabeledAction? {
        guard notice == .imageUndecodable else {
            return nil
        }
        let url = tab.url
        let actions = viewModel.actions
        return LabeledAction(title: Text("contextMenu.revealInFinder", tableName: "Workspace")) {
            actions.revealInFinder(url)
        }
    }

    /// The editor of `tab`'s text document, with the tab and line keys.
    private func editorPane(_ document: EditorDocument, of tab: EditorTab) -> some View {
        let tabs = viewModel.editorTabs
        let id = tab.id
        return EditorPaneView(
            document: document,
            editor: tab.editor,
            keyCommands: EditorTabKeyCommands.commands(for: tabs, keymap: keymap)
                + EditorLineKeyCommands.commands(for: document.buffer, keymap: keymap),
            onClose: {
                Task { await tabs.close(id) }
            }
        ) { isFocused in
            tabs.updateEditorFocus(tabID: id, isFocused: isFocused)
        }
    }

    /// The selection's Get Info; without one, the editor's empty state ("No file open"), or nothing (under a missing
    /// file's notice, or while a tab loads).
    @ViewBuilder private func details(showsSummary: Bool) -> some View {
        switch viewModel.detail.content {
        case .none:
            if showsSummary {
                emptyState
            } else {
                Spacer()
            }
        case let .item(detail):
            FileDetailView(detail: detail, icons: viewModel.icons)
        }
    }

    @ViewBuilder private var emptyStateContent: some View {
        let terminal = viewModel.terminal
        switch EditorAreaEmptyState.resolve(terminalsAsTabs: terminal.showsTerminalsAsTabs) {
        case .noFile:
            EditorEmptyStateView()
        case .noTerminal:
            TerminalEmptyStateView(canCreateTab: terminal.canCreateTab) {
                terminal.newTab()
            } onShowInPanel: {
                viewModel.showTerminalsInPanel()
            }
        }
    }

    /// Hidden under the discard, amend, Command History, project switcher, Search Everywhere, Quick Open and branch
    /// popup cards, which would otherwise cover part of it (`hidesEditorEmptyState`). Only the opacity changes, so
    /// the state keeps its layout and returns in the same place, fading back with the card (`Motion.popupDismiss`).
    private var emptyState: some View {
        let isHidden = viewModel.hidesEditorEmptyState
        return emptyStateContent
            .opacity(isHidden ? 0 : 1)
            .accessibilityHidden(when: isHidden) // Not accessibilityHidden(false): that un-hides the glyph.
            .animation(isHidden ? nil : Motion.popupDismiss, value: isHidden)
    }
}
