import SwiftUI

/// Find in Files' optional include / exclude fields (comma-separated `fnmatch` patterns, led by a + and a − glyph),
/// behind a disclosure button: under it in the sidebar, beside it on one row in the popup (`fieldsInRow`). The sidebar
/// branch has no caller left.
struct FindFiltersView: View {
    @Bindable var viewModel: FindInFilesViewModel
    var fieldsInRow = false
    /// The disclosure's text; off in a row too narrow for it and the fields. The accessibility label stays.
    var showsLabel = true
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        if fieldsInRow {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                disclosure
                    .fixedSize()
                if viewModel.showsFilters {
                    fields
                }
            }
        } else {
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                disclosure
                if viewModel.showsFilters {
                    fields
                }
            }
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var disclosure: some View {
        Button {
            viewModel.showsFilters.toggle()
        } label: {
            HStack(spacing: scale.length(Layout.spacingXSmall)) {
                Image(systemName: viewModel.showsFilters ? SymbolName.filtersExpanded : SymbolName.filtersCollapsed)
                    .uiFont(Typography.disclosureChevron)
                    .frame(width: scale.length(Layout.treeDisclosureWidth))
                if showsLabel {
                    Text("find.filters", tableName: "Search")
                        .uiFont(Typography.callout)
                }
            }
            .foregroundStyle(palette.secondaryLabel)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("find.filters", tableName: "Search"))
        .accessibilityValue(Text(
            viewModel.showsFilters ? "find.filters.expanded" : "find.filters.collapsed", tableName: "Search"
        ))
    }

    @ViewBuilder private var fields: some View {
        field(symbol: SymbolName.findIncludeField, label: "find.include.label") {
            includeField
        }
        field(symbol: SymbolName.findExcludeField, label: "find.exclude.label") {
            excludeField
        }
    }

    /// A glob field with its leading glyph (UX2-32: + include, − exclude, so a filled pair still says which is which;
    /// the glyph's tooltip names the field).
    private func field(
        symbol: String, label: LocalizedStringKey, @ViewBuilder content: () -> some View
    ) -> some View {
        HStack(spacing: scale.length(Layout.spacingXSmall)) {
            Image(systemName: symbol)
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .help(Text(label, tableName: "Search"))
                .accessibilityHidden(true)
            content()
        }
        .modifier(FindPopupFieldStyle())
    }

    private var includeField: some View {
        FindPopupTextField(
            text: viewModel.includeText,
            placeholder: String(localized: "find.include.placeholder", table: "Search", bundle: bundle, locale: locale),
            accessibilityLabel: String(
                localized: "find.include.label",
                table: "Search",
                bundle: bundle,
                locale: locale
            ),
            font: Typography.body,
            textHeight: Layout.findPopupGlobTextHeight
        ) { text in
            viewModel.includeText = text
        }
    }

    private var excludeField: some View {
        FindPopupTextField(
            text: viewModel.excludeText,
            placeholder: String(localized: "find.exclude.placeholder", table: "Search", bundle: bundle, locale: locale),
            accessibilityLabel: String(
                localized: "find.exclude.label",
                table: "Search",
                bundle: bundle,
                locale: locale
            ),
            font: Typography.body,
            textHeight: Layout.findPopupGlobTextHeight
        ) { text in
            viewModel.excludeText = text
        }
    }
}
