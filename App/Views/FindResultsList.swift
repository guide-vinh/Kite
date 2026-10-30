import CoreKit
import SwiftUI

/// Find in Files' results: per file a header (icon, name, folder, number of lines; "First N matches in this file"
/// when the searcher's per-file cap was reached), then its matching lines. A click on a line opens the file there and
/// marks the line.
struct FindResultsList: View {
    let viewModel: FindInFilesViewModel
    let icons: FileIconStore
    @State private var selectedLine: FindLineID?
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(viewModel.groups) { group in
                    FindResultFileHeader(group: group, icons: icons)
                    // Identity includes the path: line numbers repeat across files in the one lazy stack.
                    ForEach(group.matches, id: \.self) { match in
                        let id = FindLineID(path: group.relativePath, line: match.line)
                        FindResultLineRow(match: match, isSelected: selectedLine == id)
                            .onTapGesture {
                                selectedLine = id
                                viewModel.open(match)
                            }
                    }
                    if group.isCapped {
                        Text(verbatim: SearchText.cappedFileNotice(count: group.matches.count))
                            .font(typography.secondary)
                            .foregroundStyle(palette.secondaryLabel)
                            .padding(.leading, Layout.spacingLarge + Layout.findResultIndent)
                            .frame(height: typography.findResultRowHeight)
                    }
                }
            }
            .padding(.bottom, Layout.spacingMedium)
        }
        .scrollContentBackground(.hidden)
    }
}
