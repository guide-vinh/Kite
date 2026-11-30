import SwiftUI

/// Search Everywhere's rows: at most `Layout.quickOpenVisibleRows` rows high, scrolled to the selection; in the All tab
/// each kind (files, actions, settings) under its header, then the "Find in Files: <query>" row. A click runs a row.
struct SearchEverywhereResults: View {
    let viewModel: SearchEverywhereViewModel
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.popupContentHeight) private var contentHeight

    var body: some View {
        let sections = viewModel.sections
        let selectedID = viewModel.selectedItem?.id
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(sections) { section in
                        if viewModel.tab == .all {
                            header(section.kind)
                        }
                        ForEach(section.items) { item in
                            tappableRow(item, selectedID: selectedID)
                        }
                    }
                    if let textSearch = viewModel.textSearchItem {
                        if !sections.isEmpty {
                            Divider()
                                .padding(.vertical, scale.length(Layout.spacingXSmall))
                        }
                        tappableRow(textSearch, selectedID: selectedID)
                    }
                }
                .padding(.vertical, scale.length(Layout.popupRowInset))
            }
            .frame(maxHeight: listHeight(sections))
            .fixedSize(horizontal: false, vertical: true)
            .popupSelectionScroll(following: selectedID) { id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private func header(_ kind: SearchEverywhereTab) -> some View {
        Text(verbatim: kind.title())
            .uiFont(Typography.sectionHeader)
            .foregroundStyle(palette.secondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.searchEverywhereSectionHeaderHeight))
            .accessibilityAddTraits(.isHeader)
    }

    private func tappableRow(_ item: SearchEverywhereItem, selectedID: String?) -> some View {
        row(item, isSelected: item.id == selectedID)
            .id(item.id)
            .onTapGesture {
                viewModel.confirm(item)
            }
    }

    @ViewBuilder
    private func row(_ item: SearchEverywhereItem, isSelected: Bool) -> some View {
        switch item {
        case let .file(row):
            QuickOpenRowView(row: row, isSelected: isSelected, icons: icons)
        case let .action(entry, highlights):
            SearchEverywhereRowView(
                symbol: SymbolName.searchEverywhereAction, title: entry.title, highlights: highlights,
                detail: entry.menuTitle, shortcut: entry.shortcutText, isEnabled: entry.isEnabled,
                isSelected: isSelected
            )
        case let .setting(_, title, tabTitle, highlights):
            SearchEverywhereRowView(
                symbol: SymbolName.searchEverywhereSetting, title: title, highlights: highlights,
                detail: tabTitle, shortcut: nil, isEnabled: true, isSelected: isSelected
            )
        case let .findInFiles(query):
            SearchEverywhereRowView(
                symbol: SymbolName.searchEverywhereFindInFiles, title: SearchText.findInFilesRow(
                    query: query, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ),
                highlights: [], detail: "", shortcut: nil, isEnabled: true, isSelected: isSelected
            )
        }
    }

    /// `listMaxHeight`, or less in the All tab so that the list's bottom edge does not leave a section's header without
    /// its first row (`SearchEverywhereListLayout`).
    private func listHeight(_ sections: [SearchEverywhereSection]) -> CGFloat {
        guard viewModel.tab == .all else {
            return listMaxHeight
        }
        return SearchEverywhereListLayout.height(
            fitting: listMaxHeight, rowCounts: sections.map(\.items.count), scale: scale
        )
    }

    /// Quick Open's budget, or the room the window leaves under the field, the tab bar and a status line, and above
    /// the footer (`PopupGeometry`).
    private var listMaxHeight: CGFloat {
        let status = viewModel.statusText == nil
            ? 0
            : scale.length(Layout.quickOpenMessageHeight) + Layout.hairlineWidth
        let aboveList = scale.length(Layout.searchEverywhereTabBarHeight) + Layout.hairlineWidth + status
        return PopupGeometry.listMaxHeight(
            contentHeight: contentHeight, fixedHeight: PopupGeometry.fixedHeight(scale: scale, extra: aboveList),
            scale: scale
        )
    }
}
