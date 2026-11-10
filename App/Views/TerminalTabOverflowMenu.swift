import SwiftUI

/// The overflowing terminal strip's overflow button (brief 42 Peer 6 fix round 1), right after the pills' viewport and
/// before "+": the 24 × 24 panel icon button showing a chevron and the number of hidden pills ("»2"). Its menu lists
/// the hidden tabs in strip order (display title, and the bell when the tab has a bell mark); choosing one selects
/// it, and the strip then scrolls it into view. Tooltip and VoiceOver label: "2 more tabs"
/// (`TerminalTabOverflowLabel`).
struct TerminalTabOverflowMenu: View {
    /// The hidden tabs, in strip order.
    let tabs: [TerminalTab]
    let onSelect: (UUID) -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let label = TerminalTabOverflowLabel.text(hiddenCount: tabs.count)
        Menu {
            ForEach(tabs) { tab in
                Button {
                    onSelect(tab.id)
                } label: {
                    item(tab)
                }
            }
        } label: {
            HStack(spacing: 0) {
                Image(systemName: SymbolName.terminalOverflow)
                    .uiFont(Typography.terminalOverflowChevron)
                Text(tabs.count, format: .number)
                    .uiFont(Typography.terminalOverflowCount)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.terminalOverflowCountMinimumScale)
            }
        }
        .menuStyle(.button)
        .buttonStyle(IconButtonStyle(surface: .panel))
        .menuIndicator(.hidden)
        .tint(palette.secondaryLabel)
        .frame(width: scale.length(Layout.iconButtonSize), height: scale.length(Layout.iconButtonSize))
        .accessibilityLabel(Text(verbatim: label))
        .help(label)
    }

    /// A menu item: the tab's display title (`TerminalTab.displayTitle`), with the bell icon when it has a bell mark.
    @ViewBuilder private func item(_ tab: TerminalTab) -> some View {
        if tab.bell.isMarked {
            Label {
                Text(verbatim: tab.displayTitle)
            } icon: {
                Image(systemName: SymbolName.terminalBell)
            }
        } else {
            Text(verbatim: tab.displayTitle)
        }
    }
}
