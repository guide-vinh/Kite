import SwiftUI

/// One project tile (project rail spec §2): the avatar with its badges; the glass plate when hovered (`HoverFill`,
/// 120 ms fade), pressed (`PressedFill`; the switch happens on mouse-up) or current (`PressedFill` + `PanelStroke` +
/// `ChipShadow`, plus the accent bar at the rail's edge, 150 ms fade; `ProjectRailPlate`); no fades with Reduce Motion;
/// a 2 pt accent ring on the plate with keyboard focus.
/// Hovering for half a second opens the popover (an opaque `ContentBackground` card); right-click opens the context
/// menu. One accessibility button per
/// tile, its badges folded into the value (spec §5). Expanded, the same button draws the row (`ProjectRailRowContent`)
/// with the same states, popover, menu and accessibility. Dragging it reorders the rail (`ProjectRailDropDelegate`).
/// Collapsed, the tile's tooltip lists its badges' states (they are too small to hover one by one); expanded, each
/// trailing glyph has its own (`ProjectRailRowGlyphs`).
struct ProjectRailTileView: View {
    let viewModel: ProjectRailViewModel
    let item: ProjectRailItem
    let current: URL
    @State private var isHovered = false
    @State private var isPopoverShown = false
    @State private var isPointerInPopover = false
    @State private var popoverTask: Task<Void, Never>?
    @FocusState private var isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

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
            isExpanded: viewModel.isExpanded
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
        .popover(isPresented: $isPopoverShown, arrowEdge: .trailing) {
            ProjectRailPopoverView(
                item: item,
                isCurrent: isCurrent,
                shortcutSlot: viewModel.shortcutIndex(of: item.url)
            )
            .onHover { inside in
                isPointerInPopover = inside
                schedulePopover()
            }
            // Q3 (spec §15): the opaque level-3 card of the search popups, not the `.popover` vibrancy.
            .presentationBackground(palette.contentBackground)
        }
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

    private func hoverChanged(_ inside: Bool) {
        isHovered = inside
        schedulePopover()
    }

    /// Opens the popover after the hover delay while the pointer rests on the tile; closes it after a short grace once
    /// the pointer is on neither the tile nor the popover.
    private func schedulePopover() {
        popoverTask?.cancel()
        let wantsPopover = isHovered || isPointerInPopover
        guard wantsPopover != isPopoverShown else {
            return
        }
        let delay = wantsPopover ? Timing.projectRailPopoverDelay : Timing.projectRailPopoverHideGrace
        popoverTask = Task { @MainActor in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // Superseded by a newer hover change.
            }
            isPopoverShown = wantsPopover
        }
    }
}
