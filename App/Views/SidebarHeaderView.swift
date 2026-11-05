import SwiftUI

/// The sidebar's header (Floating Glass spec §2, handoff 6; no avatar, user decision Q1): under the empty title row
/// (the traffic lights' row, `\.titlebarGeometry`), the project name (13 semibold, one line) over the branch line
/// (`SidebarBranchLineView`), with the view-options button at the trailing edge.
struct SidebarHeaderView: View {
    let projectName: String
    let branchLine: SidebarBranchLine?
    let tree: FileTreeViewModel
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: titlebarGeometry.rowHeight) // The traffic lights' row: nothing else lives in it.
            HStack(alignment: .center, spacing: Layout.spacingMedium) {
                VStack(alignment: .leading, spacing: Layout.sidebarHeaderLineGap) {
                    Text(verbatim: projectName)
                        .font(Typography.sidebarProjectName)
                        .foregroundStyle(palette.label)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .accessibilityAddTraits(.isHeader)
                    SidebarBranchLineView(line: branchLine)
                }
                Spacer(minLength: 0)
                ViewOptionsMenu(viewModel: tree)
            }
            .padding(.top, Layout.sidebarHeaderTopPadding)
            .padding(.bottom, Layout.sidebarHeaderBottomPadding)
            .padding(.leading, Layout.sidebarHeaderLeadingInset)
            .padding(.trailing, Layout.sidebarHeaderTrailingInset)
        }
    }
}
