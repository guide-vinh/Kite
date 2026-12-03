import SwiftUI

/// The terminal panel's header (Floating Glass spec §2, handoff 5): 36 pt on the terminal surface, no strip fill and no
/// hairline. Left to right: the pills (`TerminalTabButton`, 24 pt, the first at x 8, 2 pt apart), then the header's
/// buttons right after the last pill (`TerminalHeaderButtons`: "+", New AI Session with its agent chevron, Maximize
/// Terminal when `maximize` is given, and the maximized header's bell button). Pills fit their titles (step 50 W5):
/// each is its natural width (`TerminalPillMeasure`: title, marks and close button) within a floor
/// (`Layout.terminalTabInlineMinWidth`) and a maximum; an inactive pill shows its extent with a faint outline
/// (`TerminalPillRestEdge`, UX2-02). When space runs out the long titles shrink, truncated with "…", down to
/// `Layout.terminalTabMinWidth`; once even that does not fit, the pills scroll at those widths in a viewport of whole
/// pills, coming to rest on pill boundaries, with the buttons pinned right after it and the agent chevron hidden
/// (`TerminalTabStripOverflow`, brief 42 Peer 6): no pill is ever drawn cut at rest. A pill's width change (its title
/// or mark changed) is applied without animation and at most once per `Timing.terminalPillWidthInterval`
/// (`TerminalPillWidthThrottle`), so a title that changes while a program runs does not make the strip jitter.
/// While the pointer is in the header, the inline pills keep their widths (`TabStripWidthFreeze`, UX1-07, UX1-08): a
/// title change or a close re-flows nothing until it leaves. The overflow buttons (`TerminalTabOverflowMenu`) list
/// the hidden tabs on the side they are hidden: "«2" before the viewport, "»2" between it and "+", or one "»5" after it
/// for both sides when there is no room for two. An edge
/// past which pills are hidden fades (`TerminalStripEdgeFade`) while the strip scrolls, never at rest (every shown pill
/// is then whole, UX2-02 review), and never where the selected pill sits; the selected pill
/// is scrolled into view clear of the fades where possible, already in the strip's first layout pass. The
/// selected pill's raised plate moves to the new pill
/// over 180 ms (`Motion.chipMove`), cross-fading in place with Reduce Motion. Pills drag (DRAGTABS,
/// `TabStripChipDrag`).
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel
    /// Snapshots only: draws a bell flash at its peak (a render cannot show the motion).
    var freezesBellFlash = false
    /// The Maximize Terminal button's state and action; `nil`: no button (a strip shown on its own).
    var maximize: TerminalMaximizeControl?
    /// Extra room before the first pill: the traffic lights' width while the terminal is maximized (the header is
    /// then the window's top row).
    var leadingInset: CGFloat = 0
    /// The Chat control at the strip's trailing end (CHATVIEW, `ChatToggleControl`); `nil`: none.
    var chat: TerminalChatViewModel?
    /// Pill drags within the strip and to and from the editor strip (DRAGTABS); `nil`: none.
    var drag: TabStripDragHandler?

    @Namespace private var chipNamespace
    /// The overflowing strip's content offset (how far its pills are scrolled), read from the pills' row; `nil` until
    /// the row first reports it (the position shown then comes from the selection: `shownFirstIndex(in:)`).
    @State private var scrollOffset: CGFloat?
    /// The pills' widths, kept while the pointer is in the header.
    @State private var widthFreeze = TabStripWidthFreeze<UUID>()
    /// The pills' natural widths as laid out: each changes at most once per interval.
    @State private var pillWidths = TerminalPillWidthThrottle<UUID>()
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    /// Send to Coordinator… in each pill's context menu (G9); `nil` leaves it out.
    @Environment(\.hubHandoff) private var hubHandoff
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            let available = proxy.size.width - 2 * scale.length(Layout.terminalHeaderLeadingInset) - leadingInset
                - chatControlRoom
            let targets = naturalWidths()
            let naturals = viewModel.panelTabs.map { pillWidths.applied[$0.id] ?? targets[$0.id] ?? 0 }
            let strip = stripModel(available: available, naturalWidths: naturals)
            tabArea(
                strip,
                widths: naturals.map(strip.width(ofNatural:)),
                room: available - buttonsWidth(compact: false)
            )
            .padding(.horizontal, scale.length(Layout.terminalHeaderLeadingInset))
            .padding(.leading, leadingInset)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
            .onChange(of: targets, initial: true) { _, targets in
                updatePillWidths { $0.update(targets, now: .now) }
            }
            .task(id: pillWidths.nextDeadline) {
                guard let deadline = pillWidths.nextDeadline else {
                    return
                }
                // `try?`: the sleep throws only when cancelled (a newer deadline replaced this one), checked next.
                try? await Task.sleep(until: deadline, clock: .continuous)
                guard !Task.isCancelled else {
                    return
                }
                updatePillWidths { $0.flush(now: .now) }
            }
        }
        .tabStripDropZone(
            .panel, handler: drag, order: viewModel.panelTabs.map(\.id),
            spacing: scale.length(Layout.terminalPillSpacing),
            leadingX: leadingInset + scale.length(Layout.terminalHeaderLeadingInset),
            lineHeight: scale.length(Layout.terminalPillHeight)
        )
        .frame(height: scale.length(Layout.terminalHeaderHeight))
    }

    /// The pills and the buttons: inline while they fit; otherwise the pills scroll in a viewport of whole pills and
    /// the overflow button and the buttons stay right after it.
    private func tabArea(_ strip: TerminalTabStripOverflow, widths: [CGFloat], room: CGFloat) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            if strip.tabsOverflow {
                let buttons = strip.overflowButtons(firstIndex: shownFirstIndex(in: strip))
                if strip.reservesLeadingButton {
                    // A fixed slot, empty while nothing is hidden on the left, so the pills never move with it.
                    Color.clear
                        .frame(width: scale.length(Layout.iconButtonSize), height: scale.length(Layout.iconButtonSize))
                        .overlay { overflowMenu(buttons.before) }
                }
                scroller(strip, widths: widths)
                overflowMenu(buttons.after)
            } else {
                tabRow(widths: widths, frozen: frozenWidths(room: room))
            }
            TerminalHeaderButtons(viewModel: viewModel, maximize: maximize, showsAgentChevron: !strip.tabsOverflow)
            Spacer(minLength: 0)
            if let chat {
                ChatToggleControl(chat: chat, tabID: viewModel.selectedTabID)
            }
        }
        .onHover { inside in
            withAnimation(Motion.chipMove(reduceMotion: reduceMotion)) { // A release re-flows smoothly, once.
                if inside {
                    widthFreeze.pointerEntered(order: viewModel.panelTabs.map(\.id))
                } else {
                    widthFreeze.pointerExited()
                }
            }
        }
    }

    /// The kept widths of the inline pills, or `nil` (each pill its own width; the scrolling pills are never kept).
    private func frozenWidths(room: CGFloat) -> [CGFloat?]? {
        widthFreeze.widths(
            count: viewModel.panelTabs.count,
            room: room,
            spacing: scale.length(Layout.terminalPillSpacing),
            minimumWidth: scale.length(Layout.terminalTabMinWidth)
        )
    }

    /// The overflowing pills: view-aligned scrolling in a viewport of `strip.visibleCount` whole pills, faded at an
    /// edge past which pills are hidden; the selected pill is scrolled into view when it (or the strip) changes.
    private func scroller(_ strip: TerminalTabStripOverflow, widths: [CGFloat]) -> some View {
        let first = shownFirstIndex(in: strip)
        let selected = index(of: viewModel.selectedTabID)
        return ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                tabRow(widths: widths, frozen: nil)
                    .scrollTargetLayout()
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        -proxy.frame(in: .scrollView).minX
                    } action: { offset in
                        scrollOffset = offset
                    }
                    // So the last resting position brings its pill to the leading edge (pills differ in width).
                    .padding(.trailing, strip.trailingPadding)
            }
            .scrollTargetBehavior(.viewAligned)
            // The first layout pass already rests on the selected pill: a `scrollTo` from `onChange(initial:)` took
            // effect only in a later pass, if one came (brief 43 Peer 7). After that the default anchor again.
            .defaultScrollAnchor(
                scrollOffset == nil ? UnitPoint(x: strip.anchorX(firstIndex: first), y: 0) : nil
            )
            .frame(width: strip.viewportWidth)
            .mask(alignment: .leading) {
                // Only between resting positions: at rest every shown pill is whole and unfaded (UX2-02 review), and
                // the room after the last whole pill (pills differ in width) shows nothing.
                let scrolling = !strip.isResting(offset: scrollOffset)
                TerminalStripEdgeFade(
                    leading: scrolling && strip.fadesLeadingEdge(firstIndex: first, selected: selected),
                    trailing: scrolling && strip.fadesTrailingEdge(firstIndex: first, selected: selected)
                )
                .frame(width: scrolling ? strip.viewportWidth : strip.shownWidth(firstIndex: first))
            }
            .onChange(of: viewModel.selectedTabID, initial: true) { reveal(in: strip, scroller: scroller) }
            .onChange(of: strip) { reveal(in: strip, scroller: scroller) }
            // The position drawn by the first pass, kept until the row reports its offset (so a selection made before
            // then scrolls from where the strip is, not from where the new selection would put it).
            .onAppear { scrollOffset = scrollOffset ?? strip.offset(firstIndex: first) }
            .onDisappear { scrollOffset = nil }
        }
    }

    /// An overflow button for pills hidden at the current resting position (none while that side shows them all).
    @ViewBuilder private func overflowMenu(_ button: TerminalTabOverflowButton?) -> some View {
        if let button {
            TerminalTabOverflowMenu(button: button, tabs: viewModel.panelTabs) { id in
                viewModel.select(id: id)
            }
        }
    }

    /// Scrolls the least that shows the selected pill clear of the fades where possible (and back within range after
    /// tabs close), resting with a whole pill at the leading edge. The scroll is not animated: an animated scroll
    /// advances only with display frames, and while the display sleeps none come, so the strip stayed where it was
    /// (brief 43 Peer 11). Without animation it lands in the next layout pass; the selection plate still moves.
    private func reveal(in strip: TerminalTabStripOverflow, scroller: ScrollViewProxy) {
        let current = shownFirstIndex(in: strip)
        let selected = index(of: viewModel.selectedTabID) ?? current
        let target = strip.firstIndex(revealing: selected, from: current)
        guard target != current, viewModel.panelTabs.indices.contains(target) else {
            return
        }
        let id = viewModel.panelTabs[target].id
        var transaction = Transaction()
        transaction.disablesAnimations = true // Also when the selection itself was made inside an animation.
        withTransaction(transaction) {
            scroller.scrollTo(id, anchor: .leading)
        }
        // Where the strip now rests, without waiting for the row to report it (it may not for a programmatic
        // scroll); the overflow buttons and the next reveal read it.
        scrollOffset = strip.offset(firstIndex: target)
    }

    /// The resting position shown: where the pills' row is scrolled to, or, before it reports an offset, the one that
    /// reveals the selected pill (`TerminalTabStripOverflow.shownFirstIndex`), which the first layout pass shows.
    private func shownFirstIndex(in strip: TerminalTabStripOverflow) -> Int {
        strip.shownFirstIndex(
            scrolled: scrollOffset.map { strip.restingFirstIndex(offset: $0) },
            selected: index(of: viewModel.selectedTabID)
        )
    }

    private func index(of id: UUID?) -> Int? {
        id.flatMap { id in viewModel.panelTabs.firstIndex { $0.id == id } }
    }

    /// Send to Coordinator… for `tab`'s context menu (G9), with its reason while disabled.
    private func sendToCoordinator(_ tab: TerminalTab) -> HubHandoffMenuEntry? {
        hubHandoff?.menuEntry(
            for: TerminalNotificationTarget(project: viewModel.projectRoot, tab: tab.id),
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
    }

    /// The pills, each `widths[slot]` wide (its natural width within the strip's bounds); `frozen` holds the kept
    /// width of each slot (`nil`: its own width).
    private func tabRow(widths: [CGFloat], frozen: [CGFloat?]?) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            ForEach(Array(viewModel.panelTabs.enumerated()), id: \.element.id) { slot, tab in
                let kept = frozen.flatMap { slot < $0.count ? $0[slot] : nil }
                let width = kept ?? (slot < widths.count ? widths[slot] : 0)
                TerminalTabButton(
                    tab: tab,
                    isSelected: tab.id == viewModel.selectedTabID,
                    agent: viewModel.agentKind(ofTab: tab.id),
                    freezesBellFlash: freezesBellFlash,
                    isRenaming: viewModel.renamingTabID == tab.id,
                    showsSecureInput: viewModel.showsSecureInput(tabID: tab.id),
                    sendToCoordinator: sendToCoordinator(tab),
                    chipNamespace: chipNamespace
                ) {
                    viewModel.select(id: tab.id)
                } onClose: {
                    viewModel.requestCloseTab(id: tab.id)
                } onBeginRename: {
                    viewModel.beginRename(id: tab.id)
                } onCommitRename: { name in
                    viewModel.commitRename(id: tab.id, name: name)
                } onCancelRename: {
                    viewModel.cancelRename(id: tab.id)
                } onMoveToEditorArea: {
                    viewModel.onMoveRequest?(tab.id)
                }
                .tabStripChip(
                    .panel, id: tab.id, item: .panelTerminal(tab.id), handler: drag,
                    isEnabled: viewModel.renamingTabID != tab.id
                )
                .chipWidth(minimum: width, maximum: width) // One modifier: the pill keeps state.
                .takesFirstClick() // UX1-12.
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { width in
                    widthFreeze.measured(width, for: tab.id)
                }
                .id(tab.id)
            }
        }
        .environment(\.hoverRecheckToken, HoverRecheckToken(viewModel.panelTabs.map(\.id)))
        .frame(height: scale.length(Layout.terminalHeaderHeight))
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
    }

    /// The strip's geometry for pills of `naturalWidths` in `available` (the header minus its insets).
    private func stripModel(available: CGFloat, naturalWidths: [CGFloat]) -> TerminalTabStripOverflow {
        TerminalTabStripOverflow(
            available: available,
            naturalWidths: naturalWidths,
            floor: scale.length(Layout.terminalTabInlineMinWidth),
            minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
            maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
            buttonsWidth: buttonsWidth(compact: false),
            compactButtonsWidth: buttonsWidth(compact: true),
            overflowButtonWidth: scale.length(Layout.terminalHeaderOverflowButtonWidth),
            spacing: scale.length(Layout.terminalPillSpacing)
        )
    }

    /// Each tab's pill at its natural width (title, marks, close button), measured in this pass.
    private func naturalWidths() -> [UUID: CGFloat] {
        let measure = TerminalPillMeasure(scale: scale, titlePointSize: typography.pillTitlePointSize)
        return Dictionary(uniqueKeysWithValues: viewModel.panelTabs.map { tab in
            let mark = TerminalPillMark.resolve(
                hasExited: tab.hasExited, isRunning: tab.isRunning, agent: viewModel.agentKind(ofTab: tab.id)
            )
            return (tab.id, measure.naturalWidth(
                of: tab, mark: mark, showsSecureInput: viewModel.showsSecureInput(tabID: tab.id)
            ))
        })
    }

    /// Changes the laid-out pill widths without animation (a width change never slides the strip).
    private func updatePillWidths(_ change: (inout TerminalPillWidthThrottle<UUID>) -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            change(&pillWidths)
        }
    }

    /// The room the Chat control keeps at the trailing end (B's button or A's segments, with the gap before it).
    private var chatControlRoom: CGFloat {
        guard let chat else {
            return 0
        }
        let room = chat.layout == .besideTerminal ? Layout.chatToggleButtonRoom : Layout.chatSegmentedControlRoom
        return scale.length(room)
    }

    /// The room the buttons after the pills take: with the agent chevron (inline pills) or without it (`compact`,
    /// scrolling pills), and the maximized header's bell button when it shows.
    private func buttonsWidth(compact: Bool) -> CGFloat {
        let bell = maximize?.bellJump == nil ? 0 : scale.length(Layout.terminalHeaderBellButtonWidth)
        let buttons = compact ? Layout.terminalHeaderCompactButtonsWidth : Layout.terminalHeaderButtonsWidth
        return scale.length(buttons) + bell
    }
}
