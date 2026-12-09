import SwiftUI

/// The sidebar's header (Floating Glass spec §2, handoff 6; no avatar, user decision Q1): under the empty title row
/// (the traffic lights' row, `\.titlebarGeometry`), the project name (13 semibold, one line) over the branch button
/// (`SidebarBranchButton`), with the view-options button at the trailing edge.
struct SidebarHeaderView: View {
    let projectName: String
    let branchLine: SidebarBranchLine?
    let branchPopup: BranchPopupViewModel
    let toggleBranches: @MainActor () -> Void
    let tree: FileTreeViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The traffic lights' row: nothing else lives in it. A window-drag view, so a double click there runs the
            // title-band action read at the click (`TitlebarDoubleClickMonitor`); over a clear SwiftUI row AppKit ran
            // its own action with the value it read at launch (hosted diag 48343414796, TITLEZOOM4).
            WindowDragStrip()
                .frame(height: titlebarGeometry.rowHeight)
            HStack(alignment: .center, spacing: scale.length(Layout.spacingMedium)) {
                VStack(alignment: .leading, spacing: scale.length(Layout.sidebarHeaderLineGap)) {
                    Text(verbatim: projectName)
                        .uiFont(Typography.sidebarProjectName)
                        .foregroundStyle(palette.label)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .accessibilityAddTraits(.isHeader)
                    SidebarBranchButton(line: branchLine, popup: branchPopup, toggle: toggleBranches)
                }
                .frame(maxWidth: .infinity, alignment: .leading) // A spacer would cost the line a second gap.
                ViewOptionsMenu(viewModel: tree)
                    .fixedSize() // Its true width: a menu reports 0 as its minimum, and the line would take its room.
            }
            .padding(.top, scale.length(Layout.sidebarHeaderTopPadding))
            .padding(.bottom, scale.length(Layout.sidebarHeaderBottomPadding))
            .padding(.leading, scale.length(Layout.sidebarHeaderLeadingInset))
            .padding(.trailing, scale.length(Layout.sidebarHeaderTrailingInset))
            // The title band reaches one panel gutter below the traffic lights' row (`TitlebarDoubleClickTarget`):
            // that strip of the header's top padding is a window-drag view too (TITLEZOOM7: win:45 hit the sidebar's
            // SwiftUI content, so the monitor passed the click on).
            .background(alignment: .top) {
                WindowDragStrip()
                    .frame(height: Layout.panelGutter)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
