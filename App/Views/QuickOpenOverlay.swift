import SwiftUI

/// Quick Open's card at the top centre of the project window (Xcode's Open Quickly): the query field, then the
/// results (at most `Layout.quickOpenVisibleRows` visible, the list scrolls to the selection), or the index error /
/// "Indexing…" / "No matches". A faint scrim covers the window's whole content, the title-bar row included; a click on
/// it dismisses the card (`QuickOpenScrim`, an AppKit view, so a click in the row is not taken as a window drag).
/// Colours come from the theme's palette.
struct QuickOpenOverlay: View {
    let viewModel: QuickOpenViewModel
    let icons: FileIconStore
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack(alignment: .top) {
            palette.label.opacity(Layout.quickOpenScrimOpacity)
                .allowsHitTesting(false)
                .overlay {
                    QuickOpenScrim(dismiss: viewModel.dismiss)
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            card
                .padding(.top, Layout.quickOpenTopInset)
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            field
            if let message {
                Divider()
                Text(message)
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: Layout.quickOpenMessageHeight)
            } else if !viewModel.rows.isEmpty {
                Divider()
                results
            }
        }
        .frame(width: Layout.quickOpenWidth)
        .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .shadow(color: .black.opacity(Layout.quickOpenShadowOpacity), radius: Layout.quickOpenShadowRadius)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("quickOpen.accessibility.field", tableName: "Search"))
    }

    private var field: some View {
        HStack(spacing: Layout.spacingMedium) {
            Image(systemName: SymbolName.search)
                .font(Typography.body)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            QuickOpenField(
                viewModel: viewModel,
                placeholder: String(localized: "quickOpen.placeholder", table: "Search")
            )
        }
        .padding(.horizontal, Layout.spacingXLarge)
        .frame(height: Layout.quickOpenFieldHeight)
    }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.rows.enumerated()), id: \.element.id) { index, row in
                        QuickOpenRowView(row: row, isSelected: index == viewModel.selectedIndex, icons: icons)
                            .id(row.id)
                            .onTapGesture {
                                viewModel.confirm(row)
                            }
                    }
                }
                .padding(.vertical, Layout.spacingXSmall)
            }
            .frame(maxHeight: Layout.quickOpenRowHeight * Layout.quickOpenVisibleRows)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: viewModel.selectedIndex) { _, index in
                if viewModel.rows.indices.contains(index) {
                    proxy.scrollTo(viewModel.rows[index].id)
                }
            }
        }
    }

    /// The index error when it could not be built; "Indexing…" until it is built; "No matches" for a query that found
    /// nothing.
    private var message: String? {
        if !viewModel.isQueryEmpty, let failure = viewModel.indexFailure {
            return SearchText.quickOpenIndexFailed(reason: failure.localizedDescription)
        }
        if !viewModel.isQueryEmpty, viewModel.isIndexing {
            return String(localized: "quickOpen.indexing", table: "Search")
        }
        if viewModel.showsNoMatches {
            return String(localized: "quickOpen.noMatches", table: "Search")
        }
        return nil
    }
}
