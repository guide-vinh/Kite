import SwiftUI

/// "This session" (FR-GIT-23): the notice lines, then the files that differ from the session's baseline, in git's
/// order, or the loading, empty or failed state. Rows are read-only (`GitChangeRowView` without actions): no stage,
/// unstage or discard, no keys for them, and `\.gitChanges` is never published here, so the Git menu's Changes items
/// stay disabled. A click opens the row's session diff in the preview tab, a double click or ↩ pins it.
struct SessionChangesListView: View {
    let sessionChanges: SessionChangesViewModel
    let actions: FileTreeActionsViewModel
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.changesRowHoverOverride) private var hoverOverride

    var body: some View {
        switch sessionChanges.state {
        case .idle, .loading:
            LoadingStateView(label: Text("git.session.loading", tableName: "Git"))
        case let .failed(_, message):
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text("git.session.failed.title", tableName: "Git"),
                message: Text(verbatim: message),
                placement: .sidebarTop
            )
        case let .loaded(target, rows, _):
            VStack(alignment: .leading, spacing: 0) {
                notices
                if rows.isEmpty {
                    EmptyStateView(
                        style: .compact,
                        systemImage: SymbolName.clean,
                        title: Text("git.session.empty.title", tableName: "Git"),
                        message: Text("git.session.empty.message", tableName: "Git"),
                        placement: .sidebarTop
                    )
                } else {
                    list(rows, repositoryRoot: target.repositoryRoot)
                }
            }
        }
    }

    private var notices: some View {
        ForEach(sessionChanges.notices, id: \.self) { notice in
            Label {
                Text(verbatim: notice.text(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            } icon: {
                Image(systemName: SymbolName.notice)
            }
            .uiFont(Typography.changeNothingStaged)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(2)
            .help(Text(verbatim: notice.help(bundle: LocalizedBundle.bundle(for: locale), locale: locale) ?? ""))
            .padding(.leading, Layout.sidebarListContentInset) // The icon on the rows' letter column.
            .padding(.trailing, scale.length(Layout.sidebarNavigatorInset))
            .padding(.bottom, scale.length(Layout.spacingXSmall))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func list(_ rows: [GitChangeRow], repositoryRoot: URL) -> some View {
        List(selection: selection) {
            ForEach(rows) { row in
                let isForcedHover = hoverOverride == row.rowID
                SidebarListRow(style: selectionStyle(of: row), isForcedHover: isForcedHover) {
                    GitChangeRowView(row: row, isForcedHover: isForcedHover) // No `perform`: no actions on hover.
                }
                .takesFirstClick() // UX1-12.
                .tag(row.rowID)
                .simultaneousGesture(TapGesture(count: 2).onEnded {
                    sessionChanges.openPermanently(row)
                })
                .contextMenu {
                    let menu = actions.menu(for: actions.changeTarget(for: row, repositoryRoot: repositoryRoot))
                    FileContextMenuContent(menu: menu) { action in
                        actions.perform(action, from: menu)
                    }
                }
            }
        }
        .onKeyPress(.return) {
            sessionChanges.openSelection()
            return .handled
        }
        .focused($isListFocused)
        .toolWindowFocus(focus, isFocused: $isListFocused)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, typography.changeRowHeight)
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
    }

    private var selection: Binding<GitChangeRowID?> {
        Binding(
            get: { sessionChanges.selection },
            set: { sessionChanges.userSelected($0) }
        )
    }

    private func selectionStyle(of row: GitChangeRow) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: sessionChanges.selection == row.rowID,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
