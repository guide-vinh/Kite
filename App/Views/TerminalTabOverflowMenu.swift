import SwiftUI

/// An overflow button of the overflowing terminal strip (brief 42 Peer 6 fix round 1, brief 43 Peer 5 item 9): the
/// 24 × 24 panel icon button with a chevron toward the hidden pills and their number: "«2" before the viewport for the
/// pills hidden on the left, "»2" after it for those on the right, "‹2›3" when one button stands for both sides
/// (`TerminalTabOverflowButton`). Its menu lists those tabs in strip order (the left ones, a divider, the right ones;
/// display title, and the bell when the tab has a bell mark); choosing one selects it, and the strip then scrolls it
/// into view. Tooltip and VoiceOver label: `TerminalTabOverflowLabel` ("2 more tabs on the left").
struct TerminalTabOverflowMenu: View {
    let button: TerminalTabOverflowButton
    /// The strip's tabs, in order (the button's indices point into them).
    let tabs: [TerminalTab]
    let onSelect: (UUID) -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let label = TerminalTabOverflowLabel.text(
            for: button, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
        Menu {
            items(button.leading)
            if button.direction == .both {
                Divider()
            }
            items(button.trailing)
        } label: {
            HStack(spacing: 0) {
                switch button.direction {
                case .leading:
                    chevron(SymbolName.terminalOverflowLeading)
                    count(button.leading.count)
                case .trailing:
                    chevron(SymbolName.terminalOverflow)
                    count(button.trailing.count)
                case .both:
                    chevron(SymbolName.terminalOverflowBothLeading)
                    count(button.leading.count)
                    chevron(SymbolName.terminalOverflowBothTrailing)
                    count(button.trailing.count)
                }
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

    private func chevron(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .uiFont(Typography.terminalOverflowChevron)
    }

    private func count(_ value: Int) -> some View {
        Text(value, format: .number)
            .uiFont(Typography.terminalOverflowCount)
            .lineLimit(1)
            .minimumScaleFactor(Layout.terminalOverflowCountMinimumScale)
    }

    private func items(_ indices: [Int]) -> some View {
        ForEach(indices.filter { tabs.indices.contains($0) }, id: \.self) { index in
            let tab = tabs[index]
            Button {
                onSelect(tab.id)
            } label: {
                item(tab)
            }
        }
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
