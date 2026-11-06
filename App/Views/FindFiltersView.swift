import SwiftUI

/// Find in Files' optional include / exclude fields (comma-separated `fnmatch` patterns), behind a disclosure button:
/// under it in the sidebar, beside it on one row in the popup (`fieldsInRow`).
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
        TextField(String(localized: "find.include.placeholder", table: "Search"), text: $viewModel.includeText)
            .findFieldStyle(inPopup: fieldsInRow)
            .accessibilityLabel(Text("find.include.label", tableName: "Search"))
        TextField(String(localized: "find.exclude.placeholder", table: "Search"), text: $viewModel.excludeText)
            .findFieldStyle(inPopup: fieldsInRow)
            .accessibilityLabel(Text("find.exclude.label", tableName: "Search"))
    }
}
