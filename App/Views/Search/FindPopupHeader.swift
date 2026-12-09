import AppKit
import SwiftUI

/// The Find in Files popup's filter line (Floating Glass spec §2 "Popups"), under the query row: the
/// `line.3.horizontal.decrease` glyph, the include / exclude globs behind their disclosure (`FindFiltersView`), and on
/// the right the search's state — "Searching…", "Showing first N results" (SunText, as in the sidebar) or
/// "Matches: n · Files: m". The card's "Find in Files" title is its accessibility label.
struct FindPopupHeader: View {
    let viewModel: FindInFilesViewModel
    /// The card's width (`FindPopupGeometry`), which decides whether the disclosure keeps its label.
    let cardWidth: CGFloat
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                Image(systemName: SymbolName.findFilterLine)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                FindFiltersView(viewModel: viewModel, fieldsInRow: true, showsLabel: showsDisclosureLabel)
                Spacer(minLength: scale.length(Layout.spacingMedium))
                status
                    .uiFont(Typography.callout)
                    .lineLimit(1)
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .frame(minHeight: scale.length(Layout.findPopupTitleRowHeight))
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// Whether the disclosure keeps its label: with the fields open, only while both still fit `*Tests.swift`.
    private var showsDisclosureLabel: Bool {
        guard viewModel.showsFilters else {
            return true
        }
        let row = FindPopupFilterRow(
            cardWidth: cardWidth, scale: scale,
            labelWidth: textWidth(String(localized: "find.filters", table: "Search", bundle: bundle, locale: locale)),
            statusWidth: statusText.map(textWidth) ?? 0
        )
        return row.fieldsKeepTheirWidth
    }

    /// `text` measured in the row's font.
    private func textWidth(_ text: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: scale.textSize(Typography.callout.size))
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    /// The status text, measured the way `status` draws it.
    private var statusText: String? {
        if viewModel.isSearching {
            return String(localized: "find.searching", table: "Search", bundle: bundle, locale: locale)
        }
        if viewModel.isTruncated {
            return SearchText.truncatedNotice(limit: viewModel.resultLimit, bundle: bundle, locale: locale)
        }
        guard !viewModel.groups.isEmpty else {
            return nil
        }
        return SearchText.popupSummary(
            matches: viewModel.matchCount,
            files: viewModel.groups.count,
            bundle: bundle,
            locale: locale
        )
    }

    @ViewBuilder private var status: some View {
        if viewModel.isSearching {
            Text("find.searching", tableName: "Search")
                .foregroundStyle(palette.secondaryLabel)
        } else if viewModel.isTruncated {
            Text(verbatim: SearchText.truncatedNotice(limit: viewModel.resultLimit, bundle: bundle, locale: locale))
                .foregroundStyle(palette.sunText)
        } else if !viewModel.groups.isEmpty {
            Text(verbatim: SearchText.popupSummary(
                matches: viewModel.matchCount,
                files: viewModel.groups.count,
                bundle: bundle,
                locale: locale
            ))
            .foregroundStyle(palette.secondaryLabel)
        }
    }
}
