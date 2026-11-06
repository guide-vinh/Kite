import SwiftUI

/// One terminal tab as a Floating Glass pill (spec §9, handoff 5), 24 pt high on the terminal panel's header: its mark
/// (`TerminalPillMark`: a 7 pt `RunningIndicator` dot while the shell runs, the 11 pt `ClaudeBadge` sparkle while
/// Claude Code runs, a `stop.circle` once the shell ended), the title (follows the shell's title), then the close
/// button (shown on hover and on the selected pill). Selected = the raised chip with
/// `Label` text at medium weight; hover = `TabStripBackground` (one step down on the panel); pressed = sunk
/// (`ChipState`).
struct TerminalTabButton: View {
    let tab: TerminalTab
    let isSelected: Bool
    /// Claude Code was the tab's foreground job at the rail's last probe round (`TerminalTabsViewModel+Claude`).
    var isClaude = false
    /// Shared by the header's pills so the raised plate moves from pill to pill.
    let chipNamespace: Namespace.ID
    let onSelect: () -> Void
    let onClose: () -> Void

    @State private var isHovered = false
    @State private var isPressed = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    /// What the pill's plate shows.
    var chipState: ChipState {
        ChipState.resolve(isSelected: isSelected, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        HStack(spacing: scale.length(Layout.terminalPillInnerGap)) {
            title
            Spacer(minLength: 0)
            closeButton
        }
        .padding(.horizontal, scale.length(Layout.terminalPillHorizontalPadding))
        .frame(height: scale.length(Layout.terminalPillHeight))
        .dimmedWhenInactive(.tab(isSelected: isSelected))
        .background {
            ChipPlate(state: chipState, isSelected: isSelected, namespace: chipNamespace, surface: .terminalPanel)
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        .onTapGesture(perform: onSelect)
        .chipPressTracking($isPressed)
        .onHover { hovering in
            withAnimation(Motion.hover(isHovering: hovering)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onSelect)
        .accessibilityAction(named: Text("terminal.menu.closeTab", tableName: "Terminal"), onClose)
    }

    private var title: some View {
        HStack(spacing: scale.length(Layout.terminalPillInnerGap)) {
            mark
            Text(verbatim: tab.title)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(typography.pillTitle(selected: isSelected))
        .foregroundStyle(isSelected ? palette.label : palette.secondaryLabel)
    }

    @ViewBuilder private var mark: some View {
        switch TerminalPillMark.resolve(hasExited: tab.hasExited, isRunning: tab.isRunning, isClaude: isClaude) {
        case .exited:
            Image(systemName: SymbolName.exited)
                .accessibilityLabel(Text("terminal.tab.exited", tableName: "Terminal"))
        case .claude:
            Image(systemName: SymbolName.claudeSparkle)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.claudeBadge)
                .accessibilityLabel(Text("terminal.tab.claude", tableName: "Terminal"))
        case .running:
            Circle()
                .fill(palette.runningIndicator)
                .frame(
                    width: scale.length(Layout.terminalPillDotSize),
                    height: scale.length(Layout.terminalPillDotSize)
                )
                .accessibilityLabel(Text("terminal.tab.running", tableName: "Terminal"))
        case .none:
            EmptyView()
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
        .opacity(showsCloseButton ? Layout.fullOpacity : Layout.hiddenOpacity)
        .allowsHitTesting(showsCloseButton)
        .accessibilityLabel(Text("terminal.menu.closeTab", tableName: "Terminal"))
        .help(Text("terminal.menu.closeTab", tableName: "Terminal"))
    }

    private var showsCloseButton: Bool {
        isSelected || isHovered
    }
}
