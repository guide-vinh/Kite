import SwiftUI

/// Find in Files as a JetBrains-style popup: Quick Open's card chrome (`QuickOpenCard`: scrim, theme card background,
/// hairline, shadow) centred over the window at `FindPopupGeometry`'s size. Top: the title and the search's state
/// (`FindPopupHeader`), the query field with its case / whole word / regex toggles (`FindQueryBar`, focused when the
/// popup appears), an invalid pattern's message and the include / exclude globs on one row (`FindFiltersView`).
/// Middle: the results grouped by file (`FindResultsList`), "No results" when the search found nothing. Bottom: the
/// read-only preview of the selected line (`FindPreviewPane`, `Layout.findPopupPreviewFraction` of the card).
///
/// Keys in the field (`FindPopupKeys`): ↑/↓ move over the result lines, Return opens the selected line and closes
/// (⌘↩ / ⇧↩ keep the popup open), Esc closes (`dismiss`, which also gives the focus back). A double click on a line
/// opens it and closes.
struct FindInFilesPopup: View {
    @Bindable var viewModel: FindInFilesViewModel
    let preview: FindPreviewViewModel
    let icons: FileIconStore
    let style: FindPreviewTextStyle
    let dismiss: () -> Void
    @FocusState private var isQueryFocused: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let size = FindPopupGeometry.cardSize(in: proxy.size)
            QuickOpenCard(accessibilityLabel: title, size: size, dismiss: dismiss) {
                FindPopupHeader(viewModel: viewModel)
                query
                Divider()
                results
                Divider()
                FindPreviewPane(preview: preview, icons: icons, style: style)
                    .frame(height: (size.height * Layout.findPopupPreviewFraction).rounded())
            }
        }
        .ignoresSafeArea()
        .onChange(of: viewModel.selectedMatch, initial: true) { _, match in
            preview.show(match)
        }
        .onAppear {
            isQueryFocused = true
        }
    }

    private var title: String {
        String(localized: "findPopup.title", table: "Search")
    }

    private var query: some View {
        VStack(alignment: .leading, spacing: Layout.spacingMedium) {
            FindQueryBar(viewModel: viewModel, isQueryFocused: $isQueryFocused, keys: keys)
                .controlSize(.large)
            if let error = viewModel.patternError {
                Text(verbatim: error)
                    .font(Typography.callout)
                    .foregroundStyle(palette.sunText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            FindFiltersView(viewModel: viewModel, fieldsInRow: true)
        }
        .padding(.horizontal, Layout.spacingXLarge)
        .padding(.bottom, Layout.spacingLarge)
    }

    @ViewBuilder private var results: some View {
        if viewModel.showsNoResults {
            Text("find.noResults", tableName: "Search")
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            FindResultsList(viewModel: viewModel, icons: icons, opensOnClick: false) {
                open(keepOpen: false)
            }
            .frame(maxHeight: .infinity)
            // The fades' height is kept free above and below the content, so a scrolled-to selection never fades.
            .contentMargins(.vertical, Layout.findPopupResultsFadeHeight, for: .scrollContent)
            .mask { edgeFade }
        }
    }

    /// The results' alpha mask: opaque, fading out over `Layout.findPopupResultsFadeHeight` points at the top and
    /// bottom edges. Without it, a row the list cuts can show only an edge of its match highlights, a stray short
    /// line by the divider.
    private var edgeFade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [palette.clear, palette.label], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.findPopupResultsFadeHeight)
            Rectangle()
            LinearGradient(colors: [palette.label, palette.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Layout.findPopupResultsFadeHeight)
        }
    }

    private var keys: FindPopupKeys {
        FindPopupKeys(
            move: { viewModel.moveSelection(by: $0) },
            confirm: { open(keepOpen: $0) },
            cancel: dismiss
        )
    }

    private func open(keepOpen: Bool) {
        if viewModel.confirmSelection(), !keepOpen {
            dismiss()
        }
    }
}
