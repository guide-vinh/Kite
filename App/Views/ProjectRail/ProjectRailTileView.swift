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
/// Collapsed, the tile's tooltip lists its badges' states (they are too small to hover one by one); expanded, each
/// trailing glyph has its own (`ProjectRailRowGlyphs`).
struct ProjectRailTileView: View {
    let viewModel: ProjectRailViewModel
    let item: ProjectRailItem
    let current: URL
    @State private var isHovered = false
    @State private var hint = ProjectRailHintState()
    @State private var hintTask: Task<Void, Never>?
    @FocusState private var isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.keymap) private var keymap

    private var isCurrent: Bool {
        item.url == current
    }

    var body: some View {
        Button {
            viewModel.switchTo(item.url, from: current)
        } label: {
            EmptyView()
        }
        .buttonStyle(ProjectRailTileButtonStyle(
            item: item, isCurrent: isCurrent, isHovered: isHovered, isFocused: isFocused,
            isExpanded: viewModel.isExpanded, onPress: pressed
        ))
        .focused($isFocused)
        .focusEffectDisabled()
        .frame(width: viewModel.railWidth(at: scale), height: scale.length(Layout.projectRailTileHeight))
        .onDrag {
            viewModel.beginDrag(item.url)
            return ProjectRailDragItem.provider(for: item.url)
        }
        .onHover(perform: hoverChanged)
        .animation(Motion.railHover(reduceMotion: reduceMotion), value: isHovered)
        .animation(Motion.railSelection(reduceMotion: reduceMotion), value: isCurrent)
        .background(ProjectRailHintAnchor(
            isPresented: hint.isShown, gap: scale.length(Layout.projectRailHintGap), content: hintContent
        ))
        .contextMenu {
            ProjectRailContextMenu(viewModel: viewModel, item: item, current: current)
        }
        .help(Text(verbatim: badgesHelp))
        .accessibilityLabel(Text(verbatim: item.name))
        .accessibilityValue(Text(verbatim: ProjectRailAccessibility.value(for: item, isCurrent: isCurrent)))
        .accessibilityHint(Text("projectRail.tile.hint", tableName: "ProjectRail"))
        .modifier(ProjectRailAccessibilityActions(viewModel: viewModel, url: item.url))
    }

    /// The collapsed tile's tooltip (its badges' states, `ProjectRailGlyph.tileHelp`); empty (no tooltip) when it has
    /// none or the rail is expanded.
    private var badgesHelp: String {
        guard !viewModel.isExpanded else {
            return ""
        }
        return ProjectRailGlyph.tileHelp(
            for: item, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ) ?? ""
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
