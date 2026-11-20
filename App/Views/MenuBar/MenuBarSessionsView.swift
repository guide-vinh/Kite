import SwiftUI

/// The menu bar's AI sessions panel (step 51): one group per project (its name as a header, then its sessions,
/// `MenuBarSessionRowView`), or "No AI sessions running"; a separator; the footer (`MenuBarSessionsFooter`). The list
/// scrolls past `Layout.menuBarListMaxHeight`; its height comes from the fixed row and header heights, so the panel
/// has its size before it draws. A popup card's look: `ContentBackground`, radius `Layout.Radius.popover`, a 1 pt inner
/// `PanelStroke` (the window casts the shadow). Reads the view model, so rows, states and times follow it live; all
/// text follows the UI text size.
struct MenuBarSessionsView: View {
    let viewModel: MenuBarSessionsViewModel
    let actions: MenuBarSessionsActions
    let appName: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
    }

    var body: some View {
        let snapshot = viewModel.snapshot
        VStack(spacing: 0) {
            if snapshot.isEmpty {
                empty
            } else {
                list(snapshot)
            }
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.panelStrokeWidth)
            MenuBarSessionsFooter(
                canStartNewSession: viewModel.canStartNewSession, appName: appName, actions: actions
            )
        }
        .frame(width: scale.length(Layout.menuBarPanelWidth))
        .background(palette.contentBackground)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
        }
        .accessibilityElement(children: .contain)
    }

    private var empty: some View {
        Text(verbatim: MenuBarSessionText.empty(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.menuBarNote)
            .foregroundStyle(palette.secondaryLabel)
            .frame(maxWidth: .infinity)
            .frame(height: scale.length(Layout.menuBarEmptyHeight))
    }

    private func list(_ snapshot: MenuBarSessionsSnapshot) -> some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(snapshot.groups) { group in
                    header(group.projectName)
                    ForEach(group.rows) { row in
                        MenuBarSessionRowView(row: row, now: viewModel.now) {
                            actions.open(row)
                        }
                    }
                }
            }
            .padding(.vertical, scale.length(Layout.menuBarSectionInset))
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(listHeight(snapshot), scale.length(Layout.menuBarListMaxHeight)))
    }

    /// The list's whole height: the insets, a header per group, a row per session.
    private func listHeight(_ snapshot: MenuBarSessionsSnapshot) -> CGFloat {
        let insets = 2 * scale.length(Layout.menuBarSectionInset)
        let headers = CGFloat(snapshot.groups.count) * scale.length(Layout.menuBarGroupHeaderHeight)
        return insets + headers + CGFloat(snapshot.rows.count) * scale.length(Layout.menuBarRowHeight)
    }

    private func header(_ name: String) -> some View {
        Text(verbatim: name)
            .uiFont(Typography.sectionHeader)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarGroupHeaderHeight))
            .accessibilityAddTraits(.isHeader)
    }
}
