import SwiftUI

/// The change sections as a working staging list (git spec §4): Conflicted, Staged, Changes, Untracked. `List` owns the
/// selection (click, ⇧ and ⌘ clicks, ↑↓, accessibility); each row's look comes from `RowSelectionStyle`.
///
/// Space, ⌫ and ↩ are the list's own keys (`ChangesKeyAction`), only while it has focus; so is ⌘A
/// (`SelectAllKeyCatcher`), which selects the section. `\.gitChanges`, published only while the list has focus, enables
/// the Git menu's items. A row click opens its file; a double click pins it (`onOpenPermanently`).
struct GitChangesListView: View {
    let presentation: GitStatusPresentation
    let changes: GitChangesViewModel
    let actions: FileTreeActionsViewModel
    /// The workspace's selected file: the list follows it when an editor tab is activated.
    let selectedURL: URL?
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus
    /// ⌘↩ with the list focused.
    let onCommit: @MainActor () -> Void
    let onOpenPermanently: (URL) -> Void

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.changesRowHoverOverride) private var hoverOverride
    @Environment(\.keymap) private var keymap

    var body: some View {
        List(selection: listSelection) {
            ForEach(presentation.panelSections) { section in
                Section {
                    if section.rows.isEmpty {
                        nothingStaged
                    }
                    ForEach(section.rows) { row in
                        rowView(row)
                    }
                } header: {
                    GitSectionHeaderView(section: section) {
                        changes.performSectionLink(of: section.kind)
                    }
                }
            }
        }
        .onKeyPress(keys: ChangesKeyAction.keys) { press in
            handle(press)
        }
        .background {
            SelectAllKeyCatcher(isActive: isListFocused) {
                changes.selectSection()
            }
            ShortcutKeyCatcher(shortcut: keymap.shortcut(for: .commit), isActive: isListFocused, action: onCommit)
        }
        .focused($isListFocused)
        .toolWindowFocus(focus, isFocused: $isListFocused)
        .focusedValue(\.gitChanges, isListFocused ? changes : nil)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, typography.changeRowHeight)
        .environment(\.defaultMinListHeaderHeight, scale.length(Layout.changeSectionHeaderHeight))
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
        .animation(Motion.changeRowMove(reduceMotion: reduceMotion), value: presentation.sections)
        .onChange(of: selectedURL, initial: true) { _, url in
            changes.follow(url)
        }
    }

    private var listSelection: Binding<Set<GitChangeRowID>> {
        Binding(
            get: { changes.selection },
            set: { changes.userSelected($0) }
        )
    }

    private var nothingStaged: some View {
        Text("git.changes.nothingStaged", tableName: "Git")
            .uiFont(Typography.changeNothingStaged)
            .foregroundStyle(palette.secondaryLabel)
            .padding(.leading, scale.length(Layout.changeHeaderLeadingPadding))
            .frame(maxWidth: .infinity, minHeight: typography.changeRowHeight, alignment: .leading)
            .listRowInsets(Layout.sidebarRowInsets)
            .selectionDisabled()
    }

    private func rowView(_ row: GitChangeRow) -> some View {
        let url = row.url(in: presentation.repositoryRoot)
        let isForcedHover = hoverOverride == row.rowID
        return SidebarListRow(style: selectionStyle(of: row), isForcedHover: isForcedHover) {
            GitChangeRowView(row: row, perform: { action in
                changes.perform(action, on: [row])
            }, isForcedHover: isForcedHover)
        }
        .tag(row.rowID)
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            onOpenPermanently(url)
        })
        .contextMenu {
            GitChangeContextMenu(
                row: row, repositoryRoot: presentation.repositoryRoot, changes: changes, actions: actions
            )
        }
    }

    private func handle(_ press: KeyPress) -> KeyPress.Result {
        let action = ChangesKeyAction.action(key: press.key, modifiers: press.modifiers)
        guard let action, !changes.selection.isEmpty else {
            return .ignored
        }
        switch action {
        case .toggleStaged: changes.toggleSelection()
        case .discard: changes.requestDiscardOfSelection() // Asks first, and only about rows that can be discarded.
        case .open: changes.openSelection()
        }
        return .handled
    }

    private func selectionStyle(of row: GitChangeRow) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: changes.selection.contains(row.rowID),
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
