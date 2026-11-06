import SwiftUI

/// Find in Files' optional include / exclude fields (comma-separated `fnmatch` patterns), behind a disclosure button:
/// under it in the sidebar, beside it on one row in the popup (`fieldsInRow`). The sidebar branch has no caller left.
struct FindFiltersView: View {
    @Bindable var viewModel: FindInFilesViewModel
    var fieldsInRow = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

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

    private var disclosure: some View {
        Button {
            viewModel.showsFilters.toggle()
        } label: {
            HStack(spacing: scale.length(Layout.spacingXSmall)) {
                Image(systemName: viewModel.showsFilters ? SymbolName.filtersExpanded : SymbolName.filtersCollapsed)
                    .uiFont(Typography.disclosureChevron)
                    .frame(width: scale.length(Layout.treeDisclosureWidth))
                Text("find.filters", tableName: "Search")
                    .uiFont(Typography.callout)
            }
            .foregroundStyle(palette.secondaryLabel)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(
            viewModel.showsFilters ? "find.filters.expanded" : "find.filters.collapsed", tableName: "Search"
        ))
    }

    @ViewBuilder private var fields: some View {
        FindPopupTextField(
            text: viewModel.includeText,
            placeholder: String(localized: "find.include.placeholder", table: "Search"),
            accessibilityLabel: String(localized: "find.include.label", table: "Search"),
            font: Typography.body,
            textHeight: Layout.findPopupGlobTextHeight
        ) { text in
            viewModel.includeText = text
        }
        .modifier(FindPopupFieldStyle())
        FindPopupTextField(
            text: viewModel.excludeText,
            placeholder: String(localized: "find.exclude.placeholder", table: "Search"),
            accessibilityLabel: String(localized: "find.exclude.label", table: "Search"),
            font: Typography.body,
            textHeight: Layout.findPopupGlobTextHeight
        ) { text in
            viewModel.excludeText = text
        }
        .modifier(FindPopupFieldStyle())
    }
}
