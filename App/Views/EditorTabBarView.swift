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
/// is a terminal.
///
/// Empty band space acts as the title bar: while the tabs do not overflow, the scroll view is only as wide as its
/// chips and a `WindowDragStrip` fills the rest of the band up to the Info button; dragging it moves the window and a
/// double-click runs the system's title-bar double-click action (zoom by default). Chips keep their own clicks.
///
/// Chips drag (DRAGTABS, `TabStripChipDrag`): any tab reorders within the strip, a terminal chip drops into the
/// terminal panel's strip, and a terminal pill from the panel drops in here; the insertion line shows the slot.
struct EditorTabBarView: View {
    let viewModel: WorkspaceViewModel
    /// The band's height (`Layout.editorTabBandHeight`).
    let height: CGFloat
    /// Window-drag space before the first tab: the traffic lights' width while the sidebar column is hidden (the
    /// strip then starts at the window's leading edge), otherwise 0.
    var leadingInset: CGFloat = 0

    @Namespace private var chipNamespace
    /// The chips' widths, kept while the pointer is over them.
    @State private var widthFreeze = TabStripWidthFreeze<UUID>()
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.hubHandoff) private var hubHandoff
    @Environment(\.locale) private var locale

    private var tabs: EditorTabsViewModel {
        viewModel.editorTabs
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
                HStack(spacing: 0) {
                    scroller(available: proxy.size.width - scale.length(Layout.editorTabBandLeadingInset))
                        .layoutPriority(1) // Overflowing tabs take the whole width.
                    WindowDragStrip() // The empty space right of the tabs (none while they overflow).
                }
                .padding(.leading, scale.length(Layout.editorTabBandLeadingInset))
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            if let chat = viewModel.chat, let terminal = tabs.activeTab?.terminal {
                // TERMTAB (LIVE018): the active top-strip terminal's own Chat control, as the panel's strip has.
                ChatToggleControl(chat: chat, tabID: terminal.id)
                    .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
                    .padding(.horizontal, scale.length(Layout.editorTabBandTrailingInset))
            }
            terminalButtons
            if showsInfoButton {
                EditorInfoButton(detail: viewModel.detail.content, icons: viewModel.icons)
                    .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
                    .padding(.horizontal, scale.length(Layout.editorTabBandTrailingInset))
            }
        }
        .tabStripDropZone(
            .editor, handler: dragHandler, order: tabs.tabs.map(\.id),
            spacing: scale.length(Layout.editorTabChipSpacing),
            leadingX: leadingInset + scale.length(Layout.editorTabBandLeadingInset),
            lineHeight: scale.length(Layout.editorTabChipHeight)
        )
        .frame(height: height)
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
        let showsMaximize = tabs.activeTab?.terminal != nil || isMaximized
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
        guard let tab = tabs.activeTab else { return false }
        return tab.diff == nil ? tab.editor.document != nil || tab.editor.image != nil : tab.showsInfo == true
    }

    private func scroller(available: CGFloat) -> some View {
        let layout = TerminalTabStripLayout(
            available: available,
            count: tabs.tabs.count,
            minimumTabWidth: scale.length(Layout.editorTabMinWidth),
            maximumTabWidth: scale.length(Layout.editorTabMaxWidth),
            newTabWidth: Layout.editorTabStripNewTabWidth,
            spacing: scale.length(Layout.editorTabChipSpacing)
        )
        return ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                tabRow(
                    maxWidth: layout.tabMaximumWidth,
                    frozen: layout.tabsOverflow ? nil : frozenWidths(room: available)
                )
            }
            .scrollDisabled(!layout.tabsOverflow)
            // Without overflow the scroll view hugs its tabs, leaving the rest of the band to the drag strip.
            .fixedSize(horizontal: !layout.tabsOverflow, vertical: false)
            .onChange(of: tabs.activeTabID, initial: true) { _, id in
                if let id {
                    scroller.scrollTo(id)
                }
            }
            .onHover { inside in
                withAnimation(Motion.chipMove(reduceMotion: reduceMotion)) { // A release re-flows smoothly, once.
                    if inside {
                        widthFreeze.pointerEntered(order: tabs.tabs.map(\.id))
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
            count: tabs.tabs.count,
            room: room - Layout.editorTabStripNewTabWidth,
            spacing: scale.length(Layout.editorTabChipSpacing),
            minimumWidth: scale.length(Layout.editorTabMinWidth)
        )
    }

    /// The chips; `frozen` holds the kept width of each slot (`nil`: its natural width).
    private func tabRow(maxWidth: CGFloat, frozen: [CGFloat?]?) -> some View {
        let minimum = scale.length(Layout.editorTabMinWidth)
        return HStack(spacing: scale.length(Layout.editorTabChipSpacing)) {
            ForEach(Array(tabs.tabs.enumerated()), id: \.element.id) { slot, tab in
                let kept = frozen.flatMap { slot < $0.count ? $0[slot] : nil }
                button(for: tab)
                    .tabStripChip(
                        .editor, id: tab.id, item: .editorTab(tab.id), handler: dragHandler,
                        isEnabled: tab.terminal.map { viewModel.terminal.renamingTabID != $0.id } ?? true
                    )
                    .chipWidth(minimum: kept ?? minimum, maximum: kept ?? maxWidth) // One modifier: state is kept.
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        widthFreeze.measured(width, for: tab.id)
                    }
                    .id(tab.id)
            }
        }
        .environment(\.hoverRecheckToken, HoverRecheckToken(tabs.tabs.map(\.id)))
        .frame(height: height)
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: tabs.activeTabID)
    }

    @ViewBuilder private func button(for tab: EditorTab) -> some View {
        if let terminal = tab.terminal {
            terminalButton(for: tab, terminal: terminal)
        } else {
            fileButton(for: tab)
        }
    }

    /// TERMTAB: a terminal's chip, its actions those of the terminal panel's pill.
    private func terminalButton(for tab: EditorTab, terminal: TerminalTab) -> some View {
        let panel = viewModel.terminal
        let id = terminal.id
        return EditorTerminalTabButton(
            tab: terminal,
            isActive: tab.id == tabs.activeTabID,
            agent: panel.agentKind(ofTab: id),
            isRenaming: panel.renamingTabID == id,
            showsSecureInput: panel.showsSecureInput(tabID: id),
            sendToCoordinator: hubHandoff?.menuEntry(
                for: TerminalNotificationTarget(project: panel.projectRoot, tab: id),
                bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ),
            chipNamespace: chipNamespace,
            actions: EditorTerminalTabActions(
                select: { Task { await tabs.selectFromStrip(tab.id) } },
                close: { panel.requestCloseTab(id: id) },
                beginRename: { panel.beginRename(id: id) },
                commitRename: { panel.commitRename(id: id, name: $0) },
                cancelRename: { panel.cancelRename(id: id) },
                moveToPanel: { viewModel.showTerminalsInPanel() } // Every terminal (ADR 2026-12-04).
            )
        )
    }

    private func fileButton(for tab: EditorTab) -> some View {
        let id = tab.id
        return EditorTabButton(
            tab: tab,
            isActive: id == tabs.activeTabID,
            help: EditorTabLabel.help(for: tab.url, projectRoot: viewModel.project.url),
            chipNamespace: chipNamespace,
            menu: viewModel.editorTabMenu(for: tab)
        ) {
            Task { await tabs.selectFromStrip(id) }
        } onKeepOpen: {
            tabs.keepOpen(id)
        } onClose: {
            Task { await tabs.close(id) }
        } perform: { action in
            viewModel.perform(action, from: viewModel.editorTabMenu(for: tab))
        }
    }
}
