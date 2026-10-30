import SwiftUI

/// One terminal tab in the strip (Kite Sky; natural width, capped by the strip, 12 pt padding): a green dot while the
/// shell runs (or a `stop.circle` marker once it ended), the title (follows the shell's title), then the close button
/// (shown on hover and on the active tab). Tabs sit on the tab strip; the active one has primary text and a 2 pt
/// accent line on its bottom edge, over the strip's hairline.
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
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            title
            Spacer(minLength: 0)
            closeButton
        }
        .padding(.horizontal, Layout.terminalTabHorizontalPadding)
        .frame(maxHeight: .infinity)
        .overlay(alignment: .leading) {
            if showsLeadingSeparator {
                palette.separator.frame(width: Layout.hairlineWidth)
            }
        }
        .overlay(alignment: .bottom) {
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
        HStack(spacing: Layout.spacingMedium) {
            if tab.hasExited {
                Image(systemName: SymbolName.exited)
                    .accessibilityLabel(Text("terminal.tab.exited", tableName: "Terminal"))
            } else if tab.isRunning {
                Circle()
                    .fill(palette.runningIndicator)
                    .frame(width: Layout.terminalRunningDotSize, height: Layout.terminalRunningDotSize)
                    .accessibilityLabel(Text("terminal.tab.running", tableName: "Terminal"))
            }
            Text(verbatim: tab.title)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(typography.secondary)
        .foregroundStyle(isSelected ? palette.label : palette.secondaryLabel)
    }

    /// The 2 pt accent line on the active tab's bottom edge (inside the tab: no added height). It slides to the newly
    /// selected tab, or cross-fades in place with Reduce Motion.
    @ViewBuilder private var indicator: some View {
        let line = palette.accent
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
