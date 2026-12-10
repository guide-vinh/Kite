import CoreKit
import SwiftUI

/// Find in Files' results: per file a header (icon, name, folder, number of lines; "First N matches in this file"
/// when the searcher's per-file cap was reached), then its matching lines.
///
/// In the sidebar (`opensOnClick`) a click on a line opens the file there and marks the line (as before the popup).
/// In the popup the view model's selected line (`selectedLine`, moved by ↑/↓) has the selection fill and is scrolled
/// into view when it changes; a click only selects it (the preview follows) and a double click opens (`onOpen`, which
/// also closes the popup).
struct FindResultsList: View {
    let viewModel: FindInFilesViewModel
    let icons: FileIconStore
    var opensOnClick = true
    /// A double click on a line in the popup (`opensOnClick` false): the line is selected first.
    var onOpen: (() -> Void)?
    /// The sidebar's last clicked line.
    @State private var clickedLine: FindLineID?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.groups) { group in
                        FindResultFileHeader(group: group, icons: icons)
                        lines(of: group)
                    }
                }
                .padding(.bottom, scale.length(Layout.spacingMedium))
            }
            .scrollContentBackground(.hidden)
            .popupSelectionScroll(following: viewModel.selectedLine) { id in
                if !opensOnClick, let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    @ViewBuilder
    private func lines(of group: FindResultGroup) -> some View {
        // Identity includes the path: line numbers repeat across files in the one lazy stack.
        ForEach(group.matches, id: \.self) { match in
            let id = FindLineID(path: group.relativePath, line: match.line)
            row(match, id: id)
        }
        if group.isCapped {
            Text(verbatim: SearchText.cappedFileNotice(count: group.matches.count, bundle: bundle, locale: locale))
                .font(typography.secondary)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.leading, scale.length(Layout.spacingLarge) + scale.length(Layout.findResultIndent))
                .frame(height: typography.findResultRowHeight)
        }
    }

    @ViewBuilder
    private func row(_ match: ContentSearchMatch, id: FindLineID) -> some View {
        let isSelected = opensOnClick ? clickedLine == id : viewModel.selectedLine == id
        let line = FindResultLineRow(match: match, isSelected: isSelected).id(id)
        if opensOnClick {
            line.onTapGesture {
                clickedLine = id
                viewModel.open(match)
            }
        } else {
            line
                .onTapGesture(count: 2) {
                    viewModel.select(id)
                    onOpen?()
                }
                .simultaneousGesture(TapGesture().onEnded {
                    viewModel.select(id)
                })
        }
    }
}
