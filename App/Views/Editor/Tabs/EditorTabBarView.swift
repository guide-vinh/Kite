import SwiftUI

/// The editor panel's tab band (Floating Glass spec §2, handoff 4): 40 pt of `TabStripBackground` at the top of the
/// editor panel with a `Separator` hairline at its bottom, holding the tabs as chips (`EditorTabButton`, 28 pt, the
/// first at x 8, 2 pt apart). Chips are content-sized between `Layout.editorTabMinWidth` and `editorTabMaxWidth`; they
/// shrink equally when space runs out and, at their minimum width, the band scrolls (`TerminalTabStripLayout` with no
/// "+" width); the active chip is scrolled into view when it changes. While the pointer is over the chips, they keep
/// their widths (`TabStripWidthFreeze`, UX1-08): a close moves the next chip into the closed one's slot, its "×" under
/// the still pointer, and nothing re-flows until the pointer leaves. The selected chip's raised plate moves to the new
/// tab over 180 ms (`Motion.chipMove`), cross-fading in place with Reduce Motion. The Info button (Get Info popover)
/// sits at the trailing end while the active tab shows a text file; the Chat control (`ChatToggleControl`) while it
/// is a terminal. The terminal panel's toggle (`TerminalPanelToggleButton`) is last, so it never moves with them.
///
/// Empty band space acts as the title bar: while the tabs do not overflow, the scroll view is only as wide as its
/// chips and a `WindowDragStrip` fills the rest of the band up to the Info button; dragging it moves the window and a
/// double-click runs the system's title-bar double-click action (zoom by default). Chips keep their own clicks. The
/// band's other empty space (above, below and between the chips, the leading inset, around the buttons) is a
/// `WindowDragStrip` too, behind everything (TITLEZOOM6: above a chip the hit was the band's SwiftUI container, so the
/// title-band monitor passed the click on and AppKit ran its launch-time action; `TitlebarBandHitTests`).
///
/// Chips drag (DRAGTABS, `TabStripChipDrag`): any tab reorders within the strip, a terminal chip drops into the
/// terminal panel's strip, and a terminal pill from the panel drops in here; the insertion line shows the slot.
///
/// SPLIT: each editor pane has its own band showing that pane's tabs (`pane`); a chip dropped on the other pane's band
/// moves there. Only the trailing band holds the window's buttons (`showsWindowButtons`: the terminals' buttons,
/// Maximize and the panel's toggle), and only the focused pane's band the Info button (Get Info is the focused tab's).
struct EditorTabBarView: View {
    let viewModel: WorkspaceViewModel
    /// The band's height (`Layout.editorTabBandHeight`).
    let height: CGFloat
    /// Window-drag space before the first tab: the traffic lights' width while the sidebar column is hidden (the
    /// strip then starts at the window's leading edge), otherwise 0.
    var leadingInset: CGFloat = 0
    /// The editor pane whose tabs this band shows (SPLIT).
    var pane = EditorPane.primary
    /// Whether the band holds the window-level buttons (the trailing band).
    var showsWindowButtons = true

    @Namespace var chipNamespace
    /// The chips' widths, kept while the pointer is over them.
    @State private var widthFreeze = TabStripWidthFreeze<UUID>()
    /// Each chip's extent in the scroll viewport, and the viewport's width: the "»" menu lists the chips out of view.
    @State private var chipFrames: [UUID: ClosedRange<CGFloat>] = [:]
    @State private var viewportWidth: CGFloat = 0
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.hubHandoff) var hubHandoff
    @Environment(\.locale) var locale

    /// The scroll viewport's coordinate space (the chips' extents for the "»" menu).
    nonisolated private static let viewportSpace = "EditorTabBarView.viewport"

    var tabs: EditorTabsViewModel {
        viewModel.editorTabs
    }

    /// This pane's tabs, in strip order.
    private var paneTabs: [EditorTab] {
        tabs.tabs(in: pane)
    }

    /// The tab this pane shows.
    var paneActiveTabID: UUID? {
        tabs.activeTab(in: pane)?.id
    }

    /// Whether this band's pane has the keyboard (always while unsplit).
    private var isFocusedPane: Bool {
        tabs.panes.focusedPane == pane
    }

    /// Tab drags (DRAGTABS): any chip reorders in the strip, a terminal pill from the panel drops in.
    private var dragHandler: TabStripDragHandler {
        TabStripDragHandler(workspace: viewModel)
    }

    var body: some View {
        HStack(spacing: 0) {
            if leadingInset > 0 {
                WindowDragStrip() // Under the traffic lights while the sidebar is hidden.
                    .frame(width: leadingInset)
            }
            GeometryReader { proxy in
                let available = proxy.size.width - scale.length(Layout.editorTabBandLeadingInset)
                let layout = stripLayout(available: available)
                HStack(spacing: 0) {
                    scroller(layout, available: available)
                        .layoutPriority(1) // Overflowing tabs take the whole width.
                    if layout.tabsOverflow {
                        overflowMenu
                    }
                    WindowDragStrip() // The empty space right of the tabs (none while they overflow).
                }
                .padding(.leading, scale.length(Layout.editorTabBandLeadingInset))
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            if let chat = viewModel.chat, let terminal = tabs.activeTab(in: pane)?.terminal {
                // TERMTAB (LIVE018): the active top-strip terminal's own Chat control, as the panel's strip has.
                ChatToggleControl(chat: chat, tabID: terminal.id)
                    .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
                    .padding(.horizontal, scale.length(Layout.editorTabBandTrailingInset))
            }
            if showsWindowButtons {
                terminalButtons
            }
            if showsInfoButton {
                EditorInfoButton(detail: viewModel.detail.content, icons: viewModel.icons)
                    .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
                    .padding(.horizontal, scale.length(Layout.editorTabBandTrailingInset))
            }
            if showsWindowButtons, !viewModel.terminal.showsTerminalsAsTabs { // As editor tabs there is no panel.
                let isShown = viewModel.toolWindows.isTerminalVisible
                TerminalPanelToggleButton(isShown: isShown) { viewModel.setTerminalPanelShown(!isShown) }
                    .padding(.trailing, scale.length(Layout.editorTabBandTrailingInset))
            }
        }
        .tabStripDropZone(
            .editor(pane), handler: dragHandler, order: paneTabs.map(\.id),
            spacing: scale.length(Layout.editorTabChipSpacing),
            leadingX: leadingInset + scale.length(Layout.editorTabBandLeadingInset),
            lineHeight: scale.length(Layout.editorTabChipHeight)
        )
        .frame(height: height)
        .background { WindowDragStrip() } // The band's empty space behind the chips and buttons.
        .background(alignment: .bottom) {
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .background(palette.tabStripBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("editor.tabs.label", tableName: "Editor"))
    }

    /// The terminals' buttons (ADR 2026-12-04 terminal-layout-mode): New Tab, New AI Session and Show Terminals in
    /// Panel while the terminals are editor tabs, and Maximize (the editor area alone, live0110 item 6) while the
    /// active tab is a terminal or the
    /// editor area is maximized.
    @ViewBuilder private var terminalButtons: some View {
        let showsLayout = viewModel.terminal.showsTerminalsAsTabs
        let isMaximized = viewModel.toolWindows.isEditorMaximized
        let showsMaximize = EditorPane.allCases.contains { tabs.activeTab(in: $0)?.terminal != nil } || isMaximized
        if showsLayout || showsMaximize {
            HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
                if showsLayout {
                    // The panel header's "+" and New AI Session live here while the panel is hidden.
                    TerminalNewTabButton(viewModel: viewModel.terminal)
                    TerminalNewAISessionButton(viewModel: viewModel.terminal, showsChevron: true)
                    TerminalLayoutButton(target: .split) { viewModel.showTerminalsInPanel() }
                }
                if showsMaximize {
                    TerminalMaximizeButton(control: TerminalMaximizeControl(
                        isMaximized: isMaximized, toggle: { viewModel.toggleEditorMaximized() }
                    ))
                }
            }
            .padding(.trailing, scale.length(Layout.editorTabBandTrailingInset))
        }
    }

    /// A file tab's text or image, or a diff tab whose file exists.
    private var showsInfoButton: Bool {
        guard isFocusedPane, let tab = tabs.activeTab else { return false }
        return tab.diff == nil ? tab.editor.document != nil || tab.editor.image != nil : tab.showsInfo == true
    }

    /// `Layout.editorTabMinWidth`, or less in a strip too narrow for one such chip beside the "»" button (split panes
    /// at the minimum window): the active chip then still shows whole, with its "×".
    private func minimumChipWidth(available: CGFloat) -> CGFloat {
        min(scale.length(Layout.editorTabMinWidth), max(0, available - scale.length(Layout.iconButtonSize)))
    }

    private func stripLayout(available: CGFloat) -> TerminalTabStripLayout {
        TerminalTabStripLayout(
            available: available,
            count: paneTabs.count,
            minimumTabWidth: minimumChipWidth(available: available),
            maximumTabWidth: scale.length(Layout.editorTabMaxWidth),
            newTabWidth: Layout.editorTabStripNewTabWidth,
            spacing: scale.length(Layout.editorTabChipSpacing)
        )
    }

    /// The "»" menu of the chips out of view (audit 0.1.10 D2).
    @ViewBuilder private var overflowMenu: some View {
        let hidden = EditorTabStripVisibility.hidden(
            order: paneTabs.map(\.id), frames: chipFrames, viewport: viewportWidth
        )
        if !hidden.isEmpty {
            EditorTabOverflowMenu(hidden: paneTabs.filter { hidden.contains($0.id) }) { id in
                Task { await tabs.selectFromStrip(id) }
            }
            .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
        }
    }

    private func scroller(_ layout: TerminalTabStripLayout, available: CGFloat) -> some View {
        ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                tabRow(
                    minimum: layout.tabMinimumWidth,
                    maxWidth: layout.tabMaximumWidth,
                    frozen: layout.tabsOverflow ? nil : frozenWidths(room: available)
                )
            }
            .coordinateSpace(.named(Self.viewportSpace))
            .scrollDisabled(!layout.tabsOverflow)
            // Without overflow the scroll view hugs its tabs, leaving the rest of the band to the drag strip.
            .fixedSize(horizontal: !layout.tabsOverflow, vertical: false)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
            // The active chip is scrolled into view when it changes, and again when the strip starts to overflow or
            // its room or tabs change (audit 0.1.10 D2: tabs moved in at once overflowed with the active one hidden),
            // after the pass that lays the chips out.
            .onChange(of: EditorTabStripReveal(
                active: paneActiveTabID, layout: layout, count: paneTabs.count, available: available
            ), initial: true) { _, key in
                guard let id = key.active else { return }
                Task { @MainActor in
                    scroller.scrollTo(id)
                }
            }
            .onHover { inside in
                withAnimation(Motion.chipMove(reduceMotion: reduceMotion)) { // A release re-flows smoothly, once.
                    if inside {
                        widthFreeze.pointerEntered(order: paneTabs.map(\.id))
                    } else {
                        widthFreeze.pointerExited()
                    }
                }
            }
        }
    }

    /// The kept widths of the chips, or `nil` (natural widths).
    private func frozenWidths(room: CGFloat) -> [CGFloat?]? {
        widthFreeze.widths(
            count: paneTabs.count,
            room: room - Layout.editorTabStripNewTabWidth,
            spacing: scale.length(Layout.editorTabChipSpacing),
            minimumWidth: minimumChipWidth(available: room)
        )
    }

    /// The chips; `frozen` holds the kept width of each slot (`nil`: its natural width).
    private func tabRow(minimum: CGFloat, maxWidth: CGFloat, frozen: [CGFloat?]?) -> some View {
        HStack(spacing: scale.length(Layout.editorTabChipSpacing)) {
            ForEach(Array(paneTabs.enumerated()), id: \.element.id) { slot, tab in
                let kept = frozen.flatMap { slot < $0.count ? $0[slot] : nil }
                button(for: tab)
                    .tabStripChip(
                        .editor(pane), id: tab.id, item: .editorTab(tab.id), handler: dragHandler,
                        isEnabled: tab.terminal.map { viewModel.terminal.renamingTabID != $0.id } ?? true
                    )
                    .chipWidth(minimum: kept ?? minimum, maximum: kept ?? maxWidth) // One modifier: state is kept.
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        widthFreeze.measured(width, for: tab.id)
                    }
                    .onGeometryChange(for: ClosedRange<CGFloat>.self) { proxy in
                        let frame = proxy.frame(in: .named(Self.viewportSpace))
                        return frame.minX ... max(frame.minX, frame.maxX)
                    } action: { extent in
                        chipFrames[tab.id] = extent
                    }
                    .id(tab.id)
            }
        }
        .environment(\.hoverRecheckToken, HoverRecheckToken(paneTabs.map(\.id)))
        .frame(height: height)
        .background { WindowDragStrip() } // Above, below and between the chips, inside the scroll view.
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: paneActiveTabID)
    }
}
