import CoreKit
import SwiftUI

/// Find in Files as a JetBrains-style popup on the level-3 card (`QuickOpenCard`: scrim, `ContentBackground`,
/// `PanelStroke`, popover shadows, key cap footer) centred over the window at `FindPopupGeometry`'s size. Top: the
/// 50 pt query row (`PopupFieldRow`: the field with its case / whole word / regex toggles, `FindQueryBar`, focused
/// when the popup appears), an invalid pattern's message, then the filter line with the globs and the search's state
/// (`FindPopupHeader`).
/// Middle: the results grouped by file (`FindResultsList`), "No results" when the search found nothing. Bottom: the
/// read-only preview of the selected line (`FindPreviewPane`, `Layout.findPopupPreviewFraction` of the card).
///
/// Keys in the field (`FindPopupKeys`): ↑/↓ move over the result lines, Return opens the selected line and closes
/// (⌘↩ / ⇧↩ keep the popup open), Esc closes (`FindInFilesPopupViewModel.dismiss`, which gives the keyboard back to
/// the view that had it, remembered by `FocusRestoringAnchor`). A double click on a line opens it and closes. The
/// query field takes the keyboard when the popup appears and at each new opening (`focusRequest`).
struct FindInFilesPopup: View {
    let popup: FindInFilesPopupViewModel
    let icons: FileIconStore
    let style: FindPreviewTextStyle
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var viewModel: FindInFilesViewModel {
        popup.find
    }

    private var preview: FindPreviewViewModel {
        popup.preview
    }

    var body: some View {
        GeometryReader { proxy in
            let size = FindPopupGeometry.cardSize(in: proxy.size, scale: scale)
            QuickOpenCard(
                accessibilityLabel: title, size: size, footer: PopupFooterHint.findFooter, dismiss: popup.dismiss
            ) {
                query
                FindPopupHeader(viewModel: viewModel, cardWidth: size.width)
                results
                Divider()
                FindPreviewPane(preview: preview, icons: icons, style: style, hasResults: !viewModel.groups.isEmpty)
                    .frame(height: (size.height * Layout.findPopupPreviewFraction).rounded())
            }
        }
        .ignoresSafeArea()
        .background {
            FocusRestoringAnchor { restore in
                popup.restoreFocus = restore
            }
        }
        .onChange(of: viewModel.selectedMatch, initial: true) { _, match in
            preview.show(match)
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var title: String {
        String(localized: "findPopup.title", table: "Search", bundle: bundle, locale: locale)
    }

    /// The 50 pt query row: the field with its option toggles and the esc key cap, then an invalid pattern's message.
    private var query: some View {
        VStack(alignment: .leading, spacing: 0) {
            PopupFieldRow(symbol: SymbolName.search) {
                FindQueryBar(viewModel: viewModel, focusRequest: popup.focusRequest, keys: keys)
            }
            if let error = viewModel.patternError {
                Text(verbatim: error.message(locale: locale))
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.sunText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, scale.length(Layout.spacingXLarge))
                    .padding(.vertical, scale.length(Layout.spacingMedium))
            }
        }
    }

    @ViewBuilder private var results: some View {
        if viewModel.showsNoResults {
            Text("find.noResults", tableName: "Search")
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            FindResultsList(viewModel: viewModel, icons: icons, opensOnClick: false) {
                open(keepOpen: false)
            }
            .frame(maxHeight: .infinity)
            // The fades' height is kept free above and below the content, so a scrolled-to selection never fades.
            .contentMargins(.vertical, scale.length(Layout.findPopupResultsFadeHeight), for: .scrollContent)
            .mask { edgeFade }
        }
    }

    /// The results' alpha mask: opaque, fading out over `Layout.findPopupResultsFadeHeight` points at the top and
    /// bottom edges. Without it, a row the list cuts can show only an edge of its match highlights, a stray short
    /// line by the divider.
    private var edgeFade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [palette.clear, palette.label], startPoint: .top, endPoint: .bottom)
                .frame(height: scale.length(Layout.findPopupResultsFadeHeight))
            Rectangle()
            LinearGradient(colors: [palette.label, palette.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: scale.length(Layout.findPopupResultsFadeHeight))
        }
    }

    private var keys: FindPopupKeys {
        FindPopupKeys(
            move: { viewModel.moveSelection(by: $0) },
            confirm: { open(keepOpen: $0) },
            cancel: popup.dismiss
        )
    }

    private func open(keepOpen: Bool) {
        if viewModel.confirmSelection(), !keepOpen {
            popup.dismiss()
        }
    }
}
