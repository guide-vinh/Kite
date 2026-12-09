import SwiftUI

/// The fixed tile at the top of the project rail (step 52): Window → Coordinator as a button, drawn like the footer's
/// controls (`ProjectRailFooterButtonStyle`). Collapsed: its glyph in a 32 × 32 button; expanded: a row with the glyph,
/// "Coordinator" and its key from the current keymap. The glyph shows the coordinator's state (HUBINTRO,
/// `ProjectRailCoordinatorGlyph`); the first click shows the introduction (`CoordinatorIntroViewModel`). A hairline
/// under it sets it apart from the projects. It is no project: not draggable, no ⌥⌘ number, no context menu.
struct ProjectRailCoordinatorTile: View {
    private static let table = "ProjectRail"

    let isExpanded: Bool
    /// This window's project: the introduction shows in its window.
    var project: URL?
    /// Where the launch's errors go: this window's banner.
    let errors: WorkspaceErrorReporter?
    @Environment(\.coordinatorIntro) private var intro
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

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
            .accessibilityValue(Text(verbatim: accessibilityValue))
            .accessibilityHint(Text("projectRail.coordinator.help", tableName: Self.table))
            palette.separator
                .frame(height: Layout.hairlineWidth)
                .frame(width: isExpanded ? nil : scale.length(Layout.projectRailFooterHairlineWidth))
                .padding(.top, scale.length(Layout.projectRailCoordinatorHairlineGap))
        }
        .padding(.top, scale.length(Layout.projectRailTopPadding))
        .frame(height: Self.height(at: scale, isExpanded: isExpanded), alignment: .bottom)
    }

    private var state: CoordinatorTileState {
        intro?.tileState ?? .none
    }

    private var accessibilityValue: String {
        state.accessibilityValue(bundle: LocalizedBundle.bundle(for: locale), locale: locale) ?? ""
    }

    @ViewBuilder private var label: some View {
        if isExpanded {
            expandedRow
        } else {
            ProjectRailCoordinatorGlyph(state: state)
        }
    }

    /// `ProjectRailFooterRowLabel`'s row with the state glyph, and the "needs you" bell before the key.
    private var expandedRow: some View {
        HStack(spacing: 0) {
            ProjectRailCoordinatorGlyph(state: state)
                .dimmedWhenInactive(.chromeGlyph)
                .frame(width: scale.length(Layout.projectRailFooterGlyphSize))
            Text("projectRail.coordinator", tableName: Self.table)
                .uiFont(Typography.railFooterLabel)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .padding(.leading, scale.length(Layout.projectRailFooterRowGlyphGap))
            Spacer(minLength: scale.length(Layout.projectRailFooterRowGlyphGap))
            HStack(spacing: scale.length(Layout.spacingXSmall)) {
                if state == .needsYou {
                    Image(systemName: SymbolName.terminalBell)
                        .foregroundStyle(palette.accentText)
                }
                if let shortcut = keymap.shortcut(for: .openCoordinator) {
                    Text(verbatim: shortcut.displayText())
                        .foregroundStyle(palette.secondaryLabel)
                }
            }
            .uiFont(Typography.railFooterTrailing)
        }
        .padding(.horizontal, scale.length(Layout.projectRailFooterRowPadding))
    }

    private func launch() {
        guard let intro else {
            return
        }
        let presenter = ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
        let (errors, project) = (errors, project)
        Task {
            await intro.trigger(presenter: presenter, errors: errors, from: project)
        }
    }
}
