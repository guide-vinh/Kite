import SwiftUI

/// One terminal tab as a Floating Glass pill (spec §9, handoff 5), 24 pt high on the terminal panel's header: its mark
/// (`TerminalPillMark`: a 7 pt `RunningIndicator` dot while the shell runs, the agent's 11 pt glyph while
/// Claude Code (the `ClaudeBadge` sparkle) or Codex (its code glyph, POL2) runs, a `stop.circle` once the shell ended;
/// with a quiet "working" ring around it while the program reports progress, `TerminalPillWorkingRing`, step 50 A3),
/// the title (`TerminalTab.displayTitle`: the custom name, or the shell's title without its "<shell> — " prefix;
/// tooltip: the full session title, only while it says more than the pill or the title is truncated, `HoverTooltip`),
/// the secure input lock while on (FR-TERM-88), the bell mark (`bell.fill` in `AccentText`, after the title so the
/// state mark keeps its place, Q10; also the "needs you" mark, step 50 A3), then the close button (shown on hover and
/// on the selected pill; the hover is rechecked when the strip's tabs change under a still pointer, UX1-08). The bell
/// also flashes the pill (`TerminalBellFlashOverlay`, nothing with Reduce Motion).
/// The strip sets its width: its natural width (`TerminalPillMeasure`) within a floor and a maximum (step 50 W5).
/// Selected = the raised chip with `Label` text at medium weight; rest = a faint `PanelStroke` outline
/// (`TerminalPillRestEdge`, UX2-02); hover = `TabStripBackground` (one step down on the
/// panel); pressed = sunk (`ChipState`). A double-click (or the context menu's Rename Tab…) shows the rename field in
/// place of the title (`TerminalTabRenameField`, FR-TERM-17).
struct TerminalTabButton: View {
    let tab: TerminalTab
    let isSelected: Bool
    /// The AI agent (Claude Code or Codex) that was the tab's foreground job at the rail's last probe round
    /// (`TerminalTabsViewModel+Claude`); `nil` when none.
    var agent: TerminalAgentKind?
    /// Snapshots only: holds a flash that happened at its peak, because a render cannot show the motion.
    var freezesBellFlash = false
    /// The pill shows the rename field (FR-TERM-17).
    var isRenaming = false
    /// Secure input is on at this tab's password prompt (FR-TERM-88): the pill shows the lock.
    var showsSecureInput = false
    /// The context menu's Send to Coordinator… (G9); `nil`: not offered (renders, tests without the app's handoff).
    var sendToCoordinator: HubHandoffMenuEntry?
    /// Shared by the header's pills so the raised plate moves from pill to pill.
    let chipNamespace: Namespace.ID
    let onSelect: () -> Void
    let onClose: () -> Void
    /// Double-click and the context menu's Rename Tab… (`onBeginRename`); Return or a click elsewhere
    /// (`onCommitRename`) and Escape (`onCancelRename`) in the field.
    var onBeginRename: () -> Void = {}
    var onCommitRename: (String) -> Void = { _ in }
    var onCancelRename: () -> Void = {}

    @State private var isHovered = false
    @State private var isPressed = false
    /// The title is cut at the pill's width.
    @State private var isTitleTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.locale) private var locale

    /// What the pill's plate shows.
    var chipState: ChipState {
        ChipState.resolve(isSelected: isSelected, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        HStack(spacing: scale.length(Layout.terminalPillInnerGap)) {
            // Room the strip gives beyond the title goes after it, before the close button (`TerminalPillMeasure`).
            title
                .frame(maxWidth: .infinity, alignment: .leading)
            closeButton
        }
        .padding(.horizontal, scale.length(Layout.terminalPillHorizontalPadding))
        .frame(height: scale.length(Layout.terminalPillHeight))
        .background {
            ZStack {
                ChipPlate(state: chipState, isSelected: isSelected, namespace: chipNamespace, surface: .terminalPanel)
                restEdge
                TerminalBellFlashOverlay(generation: tab.bell.flashGeneration, freezesAtPeak: freezesBellFlash)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        .onTapGesture(perform: onSelect)
        // Alongside the single tap, so a single click still selects at once (an exclusive double tap would wait).
        .simultaneousGesture(TapGesture(count: 2).onEnded(onBeginRename), including: isRenaming ? .subviews : .all)
        .chipPressTracking($isPressed)
        .rechecksHover($isHovered)
        .onHover { hovering in
            withAnimation(Motion.hover(isHovering: hovering)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onSelect)
        .accessibilityAction(named: Text("terminal.tab.rename", tableName: "Terminal"), onBeginRename)
        .accessibilityAction(named: Text("terminal.menu.closeTab", tableName: "Terminal"), onClose)
        .contextMenu { contextMenu }
    }

    @ViewBuilder private var contextMenu: some View {
        Button(action: onBeginRename) {
            Text("terminal.tab.rename", tableName: "Terminal")
        }
        Button(action: onClose) {
            Text("terminal.menu.closeTab", tableName: "Terminal")
        }
        if let sendToCoordinator {
            Divider()
            HubHandoffMenuItems(entry: sendToCoordinator)
        }
    }

    /// The marks dim with the window (`InactiveWindowDimming.tab`); the title text keeps its colour role at full
    /// contrast (`TerminalPillTitleLook`, brief 43 A2). The tail is truncated: once the shell's prefix is gone, the
    /// start of the display title is what tells tabs apart. The tooltip keeps the full session title (`tooltip`).
    private var title: some View {
        let look = TerminalPillTitleLook.resolve(isSelected: isSelected, controlActiveState: controlActiveState)
        return HStack(spacing: scale.length(Layout.terminalPillInnerGap)) {
            mark
                .dimmedWhenInactive(.tab(isSelected: isSelected))
            if isRenaming {
                TerminalTabRenameField(
                    initialName: tab.displayTitle,
                    onCommit: onCommitRename,
                    onCancel: onCancelRename
                )
            } else {
                Text(verbatim: tab.displayTitle)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .readsTruncation(ideal: Text(verbatim: tab.displayTitle), into: $isTitleTruncated)
                    .accessibilityLabel(Text(verbatim: TerminalTabAccessibilityTitle.text(for: tab)))
            }
            secureInputMark
                .dimmedWhenInactive(.tab(isSelected: isSelected))
            bellMark
                .dimmedWhenInactive(.tab(isSelected: isSelected))
        }
        .font(typography.pillTitle(selected: isSelected))
        .foregroundStyle(look.color(in: palette))
        .opacity(look.opacity)
        .help(Text(verbatim: tooltip))
    }

    /// The full session title, while it says more than the pill shows (UX1-15). Empty: no tooltip.
    private var tooltip: String {
        HoverTooltip.text(tab.title, shown: tab.displayTitle, isTruncated: isTitleTruncated && !isRenaming) ?? ""
    }

    /// The state mark, with the "working" ring around it while the tab's program works (step 50 A3; an overlay, so
    /// the pill keeps its width).
    @ViewBuilder private var mark: some View {
        let pillMark = TerminalPillMark.resolve(
            hasExited: tab.hasExited, isRunning: tab.isRunning, agent: agent
        )
        let working = TerminalPillAgentMarks.working(state: tab.agentState, mark: pillMark)
        let bundle = LocalizedBundle.bundle(for: locale)
        if let label = TerminalPillAgentMarks.markLabel(
            mark: pillMark, working: working, bundle: bundle, locale: locale
        ) {
            stateMark(pillMark)
                .overlay {
                    if let working {
                        TerminalPillWorkingRing(
                            progress: working.progress,
                            size: pillMark == .running
                                ? Layout.terminalPillWorkingDotRingSize : Layout.terminalPillWorkingRingSize
                        )
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
        }
    }

    @ViewBuilder private func stateMark(_ pillMark: TerminalPillMark) -> some View {
        switch pillMark {
        case .exited:
            Image(systemName: SymbolName.exited)
        case let .agent(agent):
            Image(systemName: agent.markSymbol)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.agentMark(agent))
                .frame(width: TerminalPillMeasure.agentMarkWidth(agent, scale: scale))
        case .running:
            Circle()
                .fill(palette.runningIndicator)
                .frame(
                    width: scale.length(Layout.terminalPillDotSize),
                    height: scale.length(Layout.terminalPillDotSize)
                )
        case .none:
            EmptyView()
        }
    }

    /// The faint outline of a pill at rest, so an inactive tab shows its extent (UX2-02); none in the other states.
    @ViewBuilder private var restEdge: some View {
        if let edge = TerminalPillRestEdge.edge(for: chipState) {
            RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
                .strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }

    /// The lock while secure input is on at this tab's password prompt (FR-TERM-88): after the title, before the bell,
    /// in the title's colour; its own tooltip says why.
    @ViewBuilder private var secureInputMark: some View {
        if showsSecureInput {
            Image(systemName: SymbolName.terminalSecureInput)
                .uiFont(Typography.terminalPillClaude)
                .accessibilityLabel(Text("terminal.tab.secureInput", tableName: "Terminal"))
                .help(Text("terminal.tab.secureInput.help", tableName: "Terminal"))
        }
    }

    /// After the title, so it never competes with the state mark in front of it (Q10). It is also the "needs you" mark
    /// (step 50 A3): the same `bell.fill` in `AccentText`, so one symbol means "this tab wants you"; VoiceOver says
    /// which.
    @ViewBuilder private var bellMark: some View {
        if let label = TerminalPillAgentMarks.attentionLabel(
            bellMarked: tab.bell.isMarked, state: tab.agentState,
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ) {
            Image(systemName: SymbolName.terminalBell)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.accentText)
                .accessibilityLabel(Text(verbatim: label))
        }
    }

    /// Always present for accessibility (also the pill's named action); visible on hover and on the selected pill.
    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: SymbolName.dismiss)
                .uiFont(Typography.editorTabClose)
                .foregroundStyle(palette.secondaryLabel)
        }
        .buttonStyle(.borderless)
        .dimmedWhenInactive(.tab(isSelected: isSelected))
        .opacity(showsCloseButton ? Layout.fullOpacity : Layout.hiddenOpacity)
        .allowsHitTesting(showsCloseButton)
        .accessibilityLabel(Text("terminal.menu.closeTab", tableName: "Terminal"))
        .help(Text("terminal.menu.closeTab", tableName: "Terminal"))
    }

    private var showsCloseButton: Bool {
        isSelected || isHovered
    }
}
