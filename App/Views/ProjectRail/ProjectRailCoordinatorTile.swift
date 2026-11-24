import SwiftUI

/// The fixed tile at the top of the project rail (step 52): Window → Coordinator as a button, drawn like the footer's
/// controls (`ProjectRailFooterButtonStyle`). Collapsed: its glyph in a 32 × 32 button; expanded: a row with the glyph,
/// "Coordinator" and its key from the current keymap. A hairline under it sets it apart from the projects. It is no
/// project: not draggable, no ⌥⌘ number, no context menu.
struct ProjectRailCoordinatorTile: View {
    private static let table = "ProjectRail"

    let isExpanded: Bool
    /// Where the launch's errors go: this window's banner.
    let errors: WorkspaceErrorReporter?
    @Environment(\.coordinatorLauncher) private var launcher
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    /// The tile's whole height above the projects (top padding, button, gap, hairline): the tiles below start this far
    /// down (tests that hit tiles by position read it).
    static func height(at scale: UIScale, isExpanded: Bool) -> CGFloat {
        let button = isExpanded ? Layout.projectRailFooterRowHeight : Layout.projectRailFooterButtonSize
        return scale.length(Layout.projectRailTopPadding) + scale.length(button)
            + scale.length(Layout.projectRailCoordinatorHairlineGap) + Layout.hairlineWidth
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: launch) {
                label
            }
            .buttonStyle(ProjectRailFooterButtonStyle(isExpanded: isExpanded))
            .help(Text("projectRail.coordinator.help", tableName: Self.table))
            .accessibilityLabel(Text("projectRail.coordinator", tableName: Self.table))
            .accessibilityHint(Text("projectRail.coordinator.help", tableName: Self.table))
            palette.separator
                .frame(height: Layout.hairlineWidth)
                .frame(width: isExpanded ? nil : scale.length(Layout.projectRailFooterHairlineWidth))
                .padding(.top, scale.length(Layout.projectRailCoordinatorHairlineGap))
        }
        .padding(.top, scale.length(Layout.projectRailTopPadding))
        .frame(height: Self.height(at: scale, isExpanded: isExpanded), alignment: .bottom)
    }

    @ViewBuilder private var label: some View {
        if isExpanded {
            ProjectRailFooterRowLabel(
                symbol: SymbolName.railCoordinator,
                title: Text("projectRail.coordinator", tableName: Self.table),
                trailing: keymap.shortcut(for: .openCoordinator).map { .text($0.displayText()) }
            )
        } else {
            Image(systemName: SymbolName.railCoordinator)
        }
    }

    private func launch() {
        guard let launcher else {
            return
        }
        let presenter = ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
        let errors = errors
        Task {
            await launcher.launch(presenter: presenter, errors: errors)
        }
    }
}
