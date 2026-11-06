import SwiftUI

/// The project quick switcher's card (⌃⌘P): Quick Open's card (`QuickOpenCard`: scrim, look, position) with the field,
/// the open and recent projects under their headers or "No matches", and a footer that follows the selection. The list
/// takes the room the window leaves (`ProjectSwitcherGeometry`), so the field and the footer always stay inside it.
struct ProjectSwitcherOverlay: View {
    let viewModel: ProjectSwitcherViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            QuickOpenCard(
                accessibilityLabel: accessibilityLabel,
                footer: PopupFooterHint.projectSwitcherFooter(
                    for: viewModel.selectedRow, isQueryEmpty: viewModel.query.isEmpty
                ),
                dismiss: viewModel.dismiss
            ) {
                field
                list(maxHeight: ProjectSwitcherGeometry.listMaxHeight(contentHeight: proxy.size.height, scale: scale))
            }
        }
    }

    private var accessibilityLabel: String {
        String(localized: "projectSwitcher.accessibility.field")
    }

    private var field: some View {
        PopupFieldRow(symbol: SymbolName.search) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: String(localized: "projectSwitcher.placeholder"),
                accessibilityLabel: accessibilityLabel,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                },
                claimsCommandDelete: true
            )
        }
    }

    @ViewBuilder private func list(maxHeight: CGFloat) -> some View {
        let sections = viewModel.sections
        if sections.isEmpty {
            Text("quickOpen.noMatches", tableName: "Search")
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
        } else {
            ProjectSwitcherResults(viewModel: viewModel, sections: sections, maxHeight: maxHeight)
        }
    }
}
