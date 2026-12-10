import SwiftUI

/// One project tile (project rail spec §2): the avatar with its badges; the glass plate when hovered (`HoverFill`,
/// 120 ms fade), pressed (`PressedFill`; the switch happens on mouse-up) or current (`PressedFill` + `PanelStroke` +
/// `ChipShadow`, plus the accent bar at the rail's edge, 150 ms fade; `ProjectRailPlate`); no fades with Reduce Motion;
/// a 2 pt accent ring on the plate with keyboard focus.
/// Resting the pointer on it for half a second shows the hover hint (`ProjectRailPopoverView`, an opaque
/// `ContentBackground` card beside the tile, `ProjectRailHintAnchor`), which never takes the click: it goes at once on
/// mouse-down or when the pointer leaves (`ProjectRailHintState`), so one click switches whether or not it shows
/// (report R1); right-click opens the context menu. One accessibility button per tile, its badges folded into the
/// value (spec §5). Expanded, the same button draws the row (`ProjectRailRowContent`)
/// with the same states, hint, menu and accessibility. Dragging it reorders the rail (`ProjectRailDropDelegate`).
/// The tile has no tooltip: the hint already names every state its badges show, and two hints would overlap (report
/// R1); expanded, each trailing glyph has its own tooltip (`ProjectRailRowGlyphs`).
struct ProjectRailTileView: View {
    let viewModel: ProjectRailViewModel
    let item: ProjectRailItem
    let current: URL
    /// G5-C: how the tile relates to a worktree (`ProjectRailArrangement`), whether it can be dragged (a child moves
    /// with its group) and how it joins the tile above.
    var role = ProjectRailEntry.Role.project
    var isDraggable = true
    var join = ProjectRailJoin.none
    /// The rail as drawn (`ProjectRailGroupMove.groups(of:)`), for Move Up / Move Down: a group moves as one.
    var groups: [[URL]]
    @State private var isHovered = false
    @State private var hint = ProjectRailHintState()
    @State private var hintTask: Task<Void, Never>?
    @FocusState private var isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.keymap) private var keymap
    @Environment(\.projectRailForcesCollapsed) private var forcesCollapsed

    private var isCurrent: Bool {
        item.url == current
    }

    /// The rail's width: the tile's hit area spans it.
    private var width: CGFloat {
        viewModel.railWidth(at: scale, forcedCollapsed: forcesCollapsed)
    }

    /// Collapsed, the tile grows with the rail (RAILCENTER); its hint and popover stay at `scale`.
    private var tileScale: UIScale {
        viewModel.tileScale(at: scale, forcedCollapsed: forcesCollapsed)
    }

    private var worktree: ProjectRailEntry.Worktree? {
        switch role {
        case .project: nil
        case let .worktree(worktree), let .child(worktree): worktree
        }
    }

    var body: some View {
        Button {
            viewModel.switchTo(item.url, from: current)
        } label: {
            EmptyView()
        }
        .buttonStyle(ProjectRailTileButtonStyle(
            item: item, isCurrent: isCurrent, isHovered: isHovered, isFocused: isFocused,
            isExpanded: viewModel.showsExpanded(forcedCollapsed: forcesCollapsed), role: role,
            join: join, tileScale: tileScale, width: width, onPress: pressed
        ))
        .focused($isFocused)
        .focusEffectDisabled()
        .frame(width: width, height: tileScale.length(Layout.projectRailTileHeight))
        .modifier(ProjectRailTileDrag(viewModel: viewModel, url: item.url, isEnabled: isDraggable))
        .onHover(perform: hoverChanged)
        .animation(Motion.railHover(reduceMotion: reduceMotion), value: isHovered)
        .animation(Motion.railSelection(reduceMotion: reduceMotion), value: isCurrent)
        .background(ProjectRailHintAnchor(
            isPresented: hint.isShown, gap: scale.length(Layout.projectRailHintGap), content: hintContent,
            onHide: tileHidden
        ))
        .contextMenu {
            ProjectRailContextMenu(viewModel: viewModel, item: item, current: current, groups: groups)
        }
        .accessibilityLabel(Text(verbatim: item.name))
        .accessibilityValue(Text(verbatim: ProjectRailAccessibility.value(
            for: item, isCurrent: isCurrent, worktree: worktree, bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )))
        .accessibilityHint(Text("projectRail.tile.hint", tableName: "ProjectRail"))
        .modifier(ProjectRailAccessibilityActions(viewModel: viewModel, url: item.url, groups: groups))
    }

    /// The hint's card, with the environment it reads (it is hosted in its own panel).
    private var hintContent: AnyView {
        AnyView(
            ProjectRailPopoverView(
                item: item,
                isCurrent: isCurrent,
                shortcutSlot: viewModel.shortcutIndex(of: item.url)
            )
            // Q3 (spec §15): the opaque level-3 card of the search popups, not the `.popover` vibrancy.
            .background(palette.contentBackground)
            .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.panel))
            .overlay {
                RoundedRectangle(cornerRadius: Layout.Radius.panel)
                    .strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
            }
            .environment(\.uiScale, scale)
            .environment(\.palette, palette)
            .environment(\.locale, locale)
            .environment(\.keymap, keymap)
        )
    }

    private func hoverChanged(_ inside: Bool) {
        isHovered = inside
        hint.hoverChanged(inside)
        scheduleHint()
    }

    /// Hidden by a project switch: no hover exit will come, so the tile forgets the pointer (review A m1). Nothing to
    /// do for a tile the pointer is not on (most of them).
    private func tileHidden() {
        guard isHovered || hint.isShown else {
            return
        }
        hoverChanged(false)
    }

    private func pressed() {
        hint.pressed()
        scheduleHint()
    }

    /// Starts the hint's delay while the pointer rests on the tile; any hover change or press cancels it.
    private func scheduleHint() {
        hintTask?.cancel()
        hintTask = nil
        guard hint.wantsDelay else {
            return
        }
        hintTask = Task { @MainActor in
            do {
                try await Task.sleep(for: Timing.projectRailPopoverDelay)
            } catch {
                return // Superseded by a newer hover change or a press.
            }
            hint.delayElapsed()
        }
    }
}
