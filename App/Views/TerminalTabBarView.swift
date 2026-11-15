import SwiftUI

/// The terminal panel's header (Floating Glass spec §2, handoff 5): 36 pt on the terminal surface, no strip fill and no
/// hairline. Left to right: the pills (`TerminalTabButton`, 24 pt, the first at x 8, 2 pt apart), then the 24 × 24 New
/// Tab ("+"), New AI Session (sparkle) and Maximize Terminal (`TerminalMaximizeButton`, when `maximize` is given)
/// buttons right after the last pill, then (maximized, when another project of the window rang) the bell button
/// (`TerminalBellJumpButton`). Pills are natural-width up to a maximum
/// (short titles are not padded: `Layout.terminalTabInlineMinWidth`, UX2-02; an inactive pill shows its extent
/// with a faint outline, `TerminalPillRestEdge`) and shrink equally when space runs out (titles truncated with "…");
/// once even minimum-width pills do not fit, they
/// scroll in a viewport exactly a whole number of minimum-width pills wide, coming to rest on pill boundaries, with the
/// buttons pinned right after it (`TerminalTabStripOverflow`, brief 42 Peer 6): no pill is ever drawn cut at rest.
/// While the pointer is in the header, the inline pills keep their widths (`TabStripWidthFreeze`, UX1-07, UX1-08): a
/// title change or a close re-flows nothing until it leaves. The overflow buttons (`TerminalTabOverflowMenu`) list
/// the hidden tabs on the side they are hidden: "«2" before the viewport, "»2" between it and "+", or one "»5" after it
/// for both sides when there is no room for two. An edge
/// past which pills are hidden fades (`TerminalStripEdgeFade`) while the strip scrolls, never at rest (every shown pill
/// is then whole, UX2-02 review), and never where the selected pill sits; the selected pill
/// is scrolled into view clear of the fades where possible, already in the strip's first layout pass. The
/// selected pill's raised plate moves to the new pill
/// over 180 ms (`Motion.chipMove`), cross-fading in place with Reduce Motion. The branch is not here: it is in the
/// sidebar header.
struct TerminalTabBarView: View {
    let viewModel: TerminalTabsViewModel
    /// Snapshots only: draws a bell flash at its peak (a render cannot show the motion).
    var freezesBellFlash = false
    /// The Maximize Terminal button's state and action; `nil`: no button (a strip shown on its own).
    var maximize: TerminalMaximizeControl?
    /// Extra room before the first pill: the traffic lights' width while the terminal is maximized (the header is
    /// then the window's top row).
    var leadingInset: CGFloat = 0

    @Namespace private var chipNamespace
    /// The overflowing strip's content offset (how far its pills are scrolled), read from the pills' row; `nil` until
    /// the row first reports it (the position shown then comes from the selection: `shownFirstIndex(in:)`).
    @State private var scrollOffset: CGFloat?
    /// The pills' widths, kept while the pointer is in the header.
    @State private var widthFreeze = TabStripWidthFreeze<UUID>()
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        GeometryReader { proxy in
            let available = proxy.size.width - 2 * scale.length(Layout.terminalHeaderLeadingInset) - leadingInset
            let strip = TerminalTabStripOverflow(
                available: available,
                count: viewModel.tabs.count,
                minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
                maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
                buttonsWidth: buttonsWidth,
                overflowButtonWidth: scale.length(Layout.terminalHeaderOverflowButtonWidth),
                spacing: scale.length(Layout.terminalPillSpacing)
            )
            tabArea(strip, room: available - buttonsWidth)
                .padding(.horizontal, scale.length(Layout.terminalHeaderLeadingInset))
                .padding(.leading, leadingInset)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: scale.length(Layout.terminalHeaderHeight))
    }

    /// The pills and the buttons: inline while they fit; otherwise the pills scroll in a viewport of whole pills and
    /// the overflow button and the buttons stay right after it.
    private func tabArea(_ strip: TerminalTabStripOverflow, room: CGFloat) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            if strip.tabsOverflow {
                let buttons = strip.overflowButtons(firstIndex: shownFirstIndex(in: strip))
                if strip.reservesLeadingButton {
                    // A fixed slot, empty while nothing is hidden on the left, so the pills never move with it.
                    Color.clear
                        .frame(width: scale.length(Layout.iconButtonSize), height: scale.length(Layout.iconButtonSize))
                        .overlay { overflowMenu(buttons.before) }
                }
                scroller(strip)
                overflowMenu(buttons.after)
            } else {
                tabRow(
                    minWidth: scale.length(Layout.terminalTabInlineMinWidth),
                    maxWidth: strip.layout.tabMaximumWidth,
                    frozen: frozenWidths(room: room)
                )
            }
            headerButtons
            Spacer(minLength: 0)
        }
        .onHover { inside in
            withAnimation(Motion.chipMove(reduceMotion: reduceMotion)) { // A release re-flows smoothly, once.
                if inside {
                    widthFreeze.pointerEntered(order: viewModel.tabs.map(\.id))
                } else {
                    widthFreeze.pointerExited()
                }
            }
        }
    }

    /// The kept widths of the inline pills, or `nil` (natural widths; the scrolling pills are all at the minimum).
    private func frozenWidths(room: CGFloat) -> [CGFloat?]? {
        widthFreeze.widths(
            count: viewModel.tabs.count,
            room: room,
            spacing: scale.length(Layout.terminalPillSpacing),
            minimumWidth: scale.length(Layout.terminalTabMinWidth)
        )
    }

    /// The overflowing pills: view-aligned scrolling in a viewport of `strip.visibleCount` whole pills, faded at an
    /// edge past which pills are hidden; the selected pill is scrolled into view when it (or the strip) changes.
    private func scroller(_ strip: TerminalTabStripOverflow) -> some View {
        let first = shownFirstIndex(in: strip)
        let selected = index(of: viewModel.selectedTabID)
        return ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                tabRow(
                    minWidth: scale.length(Layout.terminalTabMinWidth),
                    maxWidth: strip.layout.tabMaximumWidth,
                    frozen: nil
                )
                .scrollTargetLayout()
                .onGeometryChange(for: CGFloat.self) { proxy in
                    -proxy.frame(in: .scrollView).minX
                } action: { offset in
                    scrollOffset = offset
                }
            }
            .scrollTargetBehavior(.viewAligned)
            // The first layout pass already rests on the selected pill: a `scrollTo` from `onChange(initial:)` took
            // effect only in a later pass, if one came (brief 43 Peer 7). After that the default anchor again.
            .defaultScrollAnchor(
                scrollOffset == nil ? UnitPoint(x: strip.anchorX(firstIndex: first), y: 0) : nil
            )
            .frame(width: strip.viewportWidth)
            .mask {
                // Only between resting positions: at rest every shown pill is whole and unfaded (UX2-02 review).
                let scrolling = !strip.isResting(offset: scrollOffset)
                TerminalStripEdgeFade(
                    leading: scrolling && strip.fadesLeadingEdge(firstIndex: first, selected: selected),
                    trailing: scrolling && strip.fadesTrailingEdge(firstIndex: first, selected: selected)
                )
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
            TerminalTabOverflowMenu(button: button, tabs: viewModel.tabs) { id in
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
        guard target != current, viewModel.tabs.indices.contains(target) else {
            return
        }
        let id = viewModel.tabs[target].id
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
        id.flatMap { id in viewModel.tabs.firstIndex { $0.id == id } }
    }

    /// The pills, each at its natural width within `minWidth` … `maxWidth` (inline: short titles are not padded,
    /// UX2-02; scrolling: all at the minimum); `frozen` holds the kept width of each slot (`nil`: its natural width).
    private func tabRow(minWidth minimum: CGFloat, maxWidth: CGFloat, frozen: [CGFloat?]?) -> some View {
        HStack(spacing: scale.length(Layout.terminalPillSpacing)) {
            ForEach(Array(viewModel.tabs.enumerated()), id: \.element.id) { slot, tab in
                let kept = frozen.flatMap { slot < $0.count ? $0[slot] : nil }
                TerminalTabButton(
                    tab: tab,
                    isSelected: tab.id == viewModel.selectedTabID,
                    isClaude: viewModel.isClaudeTab(tab.id),
                    freezesBellFlash: freezesBellFlash,
                    isRenaming: viewModel.renamingTabID == tab.id,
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
                }
                .chipWidth(minimum: kept ?? minimum, maximum: kept ?? maxWidth) // One modifier: the pill keeps state.
                .takesFirstClick() // UX1-12.
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { width in
                    widthFreeze.measured(width, for: tab.id)
                }
                .id(tab.id)
            }
        }
        .environment(\.hoverRecheckToken, HoverRecheckToken(viewModel.tabs.map(\.id)))
        .frame(height: scale.length(Layout.terminalHeaderHeight))
        .animation(Motion.chipMove(reduceMotion: reduceMotion), value: viewModel.selectedTabID)
    }

    @ViewBuilder private var headerButtons: some View {
        newTabButton
        newAISessionButton
        if let maximize {
            TerminalMaximizeButton(control: maximize)
            if let jump = maximize.bellJump {
                TerminalBellJumpButton(jump: jump)
            }
        }
    }

    /// The room the buttons after the pills take (with the maximized header's bell button when it shows).
    private var buttonsWidth: CGFloat {
        let bell = maximize?.bellJump == nil ? 0 : scale.length(Layout.terminalHeaderBellButtonWidth)
        return scale.length(Layout.terminalHeaderButtonsWidth) + bell
    }

    /// The New Tab button (a 24 × 24 icon button with a 14 pt glyph, no separator).
    private var newTabButton: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .takesFirstClick() // UX1-12 (a SwiftUI button already does; said here so it stays so).
        .disabled(!viewModel.canCreateTab)
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text(keymap: keymap))
    }

    /// The New AI Session button: the same 24 × 24 icon button, with the sparkle that marks an AI tab. While its tool
    /// check runs its tooltip and VoiceOver value say what it is checking for (brief 41 B3); it stays enabled, as the
    /// tab is already open and a second click opens another (UX1-10).
    private var newAISessionButton: some View {
        let checking = viewModel.aiToolBeingChecked.map { NewAISessionHelpText.checking(toolName: $0) }
        return Button {
            viewModel.newAISession()
        } label: {
            Image(systemName: SymbolName.claudeSparkle)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .disabled(!viewModel.canStartAISession)
        .accessibilityLabel(Text("terminal.newAISession", tableName: "Terminal"))
        .accessibilityValue(Text(verbatim: checking ?? ""))
        .help(checking ?? NewAISessionHelpText.text(keymap: keymap))
    }
}
