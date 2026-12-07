import SwiftUI

/// The menu bar's AI sessions panel (step 51): the account usage (`MenuBarUsageSection`); one group per project (its
/// name as a header, then its sessions,
/// `MenuBarSessionList`), or "No AI sessions running"; a separator; the footer (`MenuBarSessionsFooter`). The list
/// scrolls past `Layout.menuBarListMaxHeight` and shows it with fades; its height comes from the fixed row and header
/// heights, so the panel has its size before it draws. A popup card's look: `ContentBackground`, radius
/// `Layout.Radius.popover`, a 1 pt inner `PanelStroke` (the window casts the shadow). Reads the view model, so rows,
/// states and times follow it live; all text follows the UI text size.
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
            MenuBarUsageSection(accounts: viewModel.usage.accounts, now: viewModel.usage.now)
            separator
            if snapshot.isEmpty {
                empty
            } else {
                MenuBarSessionList(snapshot: snapshot, now: viewModel.now, actions: actions)
            }
            separator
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

    private var separator: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.panelStrokeWidth)
    }

    private var empty: some View {
        Text(verbatim: MenuBarSessionText.empty(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.menuBarNote)
            .foregroundStyle(palette.secondaryLabel)
            .frame(maxWidth: .infinity)
            .frame(height: scale.length(Layout.menuBarEmptyHeight))
    }
}
