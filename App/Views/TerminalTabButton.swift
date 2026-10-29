import SwiftUI

/// One terminal tab in the strip (natural width, capped by the strip): a leading close button (shown on hover and on
/// the active tab), the centered title (follows the shell's title) after a green dot while the shell runs, or a
/// `stop.circle` marker once it ended. The active tab takes the terminal surface, carries a 2 pt accent line on its
/// top edge and has no bottom hairline, so it merges into the content; inactive tabs keep the hairline.
struct TerminalTabButton: View {
    let tab: TerminalTab
    let isSelected: Bool
    /// Draws the separator on the leading edge (every tab but the first).
    let showsLeadingSeparator: Bool
    /// Shared by the strip's tabs so the accent indicator moves from tab to tab.
    let indicatorNamespace: Namespace.ID
    let onSelect: () -> Void
    let onClose: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            title
                .padding(.horizontal, Layout.terminalTabTitleInset)
            HStack(spacing: 0) {
                closeButton
                Spacer(minLength: 0)
            }
            .padding(.leading, Layout.spacingMedium)
        }
        .frame(maxHeight: .infinity)
        .background(isSelected ? Palette.terminalBackground : Palette.clear)
        .overlay(alignment: .bottom) {
            if !isSelected {
                Palette.separator.frame(height: Layout.hairlineWidth)
            }
        }
        .overlay(alignment: .leading) {
            if showsLeadingSeparator {
                Palette.separator.frame(width: Layout.hairlineWidth)
            }
        }
        .overlay(alignment: .top) {
            if isSelected {
                indicator
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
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
        HStack(spacing: Layout.spacingXSmall) {
            if tab.hasExited {
                Image(systemName: SymbolName.exited)
                    .accessibilityLabel(Text("terminal.tab.exited", tableName: "Terminal"))
            } else if tab.isRunning {
                Circle()
                    .fill(Palette.runningIndicator)
                    .frame(width: Layout.terminalRunningDotSize, height: Layout.terminalRunningDotSize)
                    .accessibilityLabel(Text("terminal.tab.running", tableName: "Terminal"))
            }
            Text(verbatim: tab.title)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(Typography.callout)
        .foregroundStyle(isSelected ? Palette.label : Palette.secondaryLabel)
    }

    /// The 2 pt accent line on the active tab's top edge (inside the tab: no added height). It slides to the newly
    /// selected tab, or cross-fades in place with Reduce Motion.
    @ViewBuilder private var indicator: some View {
        let line = Palette.accent
            .frame(height: Layout.terminalTabIndicatorHeight)
            .accessibilityHidden(true)
        if Motion.tabIndicatorMoves(reduceMotion: reduceMotion) {
            line.matchedGeometryEffect(id: Self.indicatorID, in: indicatorNamespace)
        } else {
            line.transition(.opacity)
        }
    }

    private static let indicatorID = "activeTabIndicator"

    /// Always present for accessibility (also the tab's named action); visible on hover and on the active tab.
    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: SymbolName.dismiss)
                .font(Typography.terminalTabClose)
                .foregroundStyle(Palette.secondaryLabel)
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
