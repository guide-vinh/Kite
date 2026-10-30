import SwiftUI

/// The sidebar's top row, level with the traffic lights (no title band): the project name after the zoom button
/// (headline, one line, tail truncation) and the view-options button at the trailing edge. Its height and leading
/// inset come from the real window (`\.titlebarGeometry`).
struct SidebarHeaderView: View {
    let projectName: String
    let tree: FileTreeViewModel
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            Text(verbatim: projectName)
                .font(Typography.headline)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            ViewOptionsMenu(viewModel: tree)
        }
        .padding(.leading, titlebarGeometry.leadingInset)
        .padding(.trailing, Layout.sidebarHeaderTrailingInset)
        .frame(height: titlebarGeometry.rowHeight)
    }
}
