import SwiftUI

/// Find in Files' optional include / exclude fields (comma-separated `fnmatch` patterns), behind a disclosure button.
struct FindFiltersView: View {
    @Bindable var viewModel: FindInFilesViewModel
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.spacingXSmall) {
            Button {
                viewModel.showsFilters.toggle()
            } label: {
                HStack(spacing: Layout.spacingXSmall) {
                    Image(systemName: viewModel.showsFilters ? SymbolName.filtersExpanded : SymbolName.filtersCollapsed)
                        .font(Typography.disclosureChevron)
                        .frame(width: Layout.treeDisclosureWidth)
                    Text("find.filters", tableName: "Search")
                        .font(Typography.callout)
                }
                .foregroundStyle(palette.secondaryLabel)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(
                viewModel.showsFilters ? "find.filters.expanded" : "find.filters.collapsed", tableName: "Search"
            ))
            if viewModel.showsFilters {
                TextField(String(localized: "find.include.placeholder", table: "Search"), text: $viewModel.includeText)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(Text("find.include.label", tableName: "Search"))
                TextField(String(localized: "find.exclude.placeholder", table: "Search"), text: $viewModel.excludeText)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(Text("find.exclude.label", tableName: "Search"))
            }
        }
    }
}
