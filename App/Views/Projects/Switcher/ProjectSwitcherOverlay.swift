import SwiftUI

/// The project quick switcher's card (⌃⌘P): Quick Open's card (`QuickOpenCard`: scrim, look, position) with the field,
/// the open and recent projects under their headers or "No matches", and a footer that follows the selection. The list
/// takes the room the window leaves (`PopupGeometry`, as every list card), so the field and the footer always stay
/// inside it.
struct ProjectSwitcherOverlay: View {
    let viewModel: ProjectSwitcherViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        QuickOpenCard(
            accessibilityLabel: accessibilityLabel,
            footer: PopupFooterHint.projectSwitcherFooter(
                for: viewModel.selectedRow, isQueryEmpty: viewModel.query.isEmpty
            ),
            dismiss: viewModel.dismiss
        ) {
            field
            list
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var accessibilityLabel: String {
        String(localized: "projectSwitcher.accessibility.field", bundle: bundle, locale: locale)
    }

    private var field: some View {
        PopupFieldRow(symbol: SymbolName.search) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: String(localized: "projectSwitcher.placeholder", bundle: bundle, locale: locale),
                accessibilityLabel: accessibilityLabel,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                },
                claimsCommandDelete: true
            )
        }
    }

    @ViewBuilder private var list: some View {
        let sections = viewModel.sections
        if sections.isEmpty {
            Text("quickOpen.noMatches", tableName: "Search")
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
        } else {
            ProjectSwitcherResults(viewModel: viewModel, sections: sections)
        }
    }
}
