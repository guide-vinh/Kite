import SwiftUI

/// The rail's footer, pinned under the tiles (project rail spec §1). Collapsed: a 24 pt hairline, then three 32 × 32
/// icon buttons: "+" (Open Folder…, the same picker as ⌘O; the project goes where "Open projects in" says), the recent
/// projects menu (not-open recents, then Clear Menu) and Expand Rail. Expanded (render 03): a full-width hairline, then
/// 30 pt rows with glyph, label and a trailing secondary text: "Open Folder…  ⌘O" (the key from the current keymap,
/// `\.keymap`; none when unbound), "Recent Projects  ›", "Collapse Rail". Every control has the tiles' hover and
/// pressed plates (`ProjectRailFooterButtonStyle`).
struct ProjectRailFooterView: View {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let errors: WorkspaceErrorReporter?
    @Environment(\.uiScale) private var scale
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
    }

    private var isExpanded: Bool {
        viewModel.isExpanded
    }

    var body: some View {
        VStack(spacing: isExpanded ? 0 : scale.length(Layout.projectRailFooterSpacing)) {
            hairline
            openFolderButton
            recentMenu
            toggleButton
        }
        .padding(.bottom, scale.length(Layout.projectRailBottomPadding))
    }

    private var hairline: some View {
        let gap = scale.length(
            isExpanded ? Layout.projectRailFooterExpandedHairlineGap : Layout.projectRailFooterHairlineGap
        )
        return palette.separator
            .frame(height: Layout.hairlineWidth)
            .frame(width: isExpanded ? nil : scale.length(Layout.projectRailFooterHairlineWidth))
            .padding(.bottom, gap - (isExpanded ? 0 : scale.length(Layout.projectRailFooterSpacing)))
    }

    private var openFolderButton: some View {
        Button {
            Task {
                await viewModel.openFolder(reportingTo: errors, presenter: presenter)
            }
        } label: {
            label(
                SymbolName.railOpenFolder, "projectRail.footer.openFolder",
                trailing: keymap.shortcut(for: .openFolder).map { .text($0.displayText()) }
            )
        }
        .buttonStyle(ProjectRailFooterButtonStyle(isExpanded: isExpanded))
        .help(Text("projectRail.footer.openFolder", tableName: Self.table))
        .accessibilityLabel(Text("projectRail.footer.openFolder", tableName: Self.table))
    }

    private var recentMenu: some View {
        Menu {
            ProjectRailRecentMenuItems(viewModel: viewModel, errors: errors, presenter: presenter)
        } label: {
            label(
                SymbolName.railRecentProjects,
                "projectRail.footer.recent",
                trailing: .symbol(SymbolName.railMenuChevron)
            )
        }
        .menuStyle(.button)
        .buttonStyle(ProjectRailFooterButtonStyle(isExpanded: isExpanded))
        .menuIndicator(.hidden)
        .help(Text("projectRail.footer.recent", tableName: Self.table))
        .accessibilityLabel(Text("projectRail.footer.recent", tableName: Self.table))
    }

    private var toggleButton: some View {
        Button {
            withAnimation(Motion.railExpand(reduceMotion: reduceMotion)) {
                viewModel.toggleExpanded()
            }
        } label: {
            label(SymbolName.railToggle, toggleKey, trailing: nil)
        }
        .buttonStyle(ProjectRailFooterButtonStyle(isExpanded: isExpanded))
        .help(Text(toggleKey, tableName: Self.table))
        .accessibilityLabel(Text(toggleKey, tableName: Self.table))
    }

    private var toggleKey: LocalizedStringKey {
        isExpanded ? "projectRail.footer.collapse" : "projectRail.footer.expand"
    }

    /// Collapsed: the glyph alone; expanded: the full row.
    @ViewBuilder private func label(
        _ symbol: String,
        _ title: LocalizedStringKey,
        trailing: ProjectRailFooterRowLabel.Trailing?
    ) -> some View {
        if isExpanded {
            ProjectRailFooterRowLabel(symbol: symbol, title: Text(title, tableName: Self.table), trailing: trailing)
        } else {
            Image(systemName: symbol)
        }
    }
}
