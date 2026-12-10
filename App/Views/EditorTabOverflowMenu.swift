import SwiftUI

/// The overflowing editor strip's "»" button (audit 0.1.10 D2), after the chips: the panel strip's overflow look
/// (chevron and count, `TerminalTabOverflowMenu`) and a menu of the chips out of view, in strip order (a file's name,
/// a terminal's title). Choosing one selects it; the strip then scrolls it into view. Tooltip and VoiceOver label:
/// "2 more tabs" (`TerminalTabOverflowLabel`).
struct EditorTabOverflowMenu: View {
    /// The hidden tabs, in strip order.
    let hidden: [EditorTab]
    let onSelect: (UUID) -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let label = TerminalTabOverflowLabel.text(
            hiddenCount: hidden.count, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
        Menu {
            ForEach(hidden, id: \.id) { tab in
                Button {
                    onSelect(tab.id)
                } label: {
                    Text(verbatim: tab.terminal?.displayTitle ?? tab.fileName)
                }
            }
        } label: {
            HStack(spacing: 0) {
                Image(systemName: SymbolName.terminalOverflow)
                    .uiFont(Typography.terminalOverflowChevron)
                Text(hidden.count, format: .number)
                    .uiFont(Typography.terminalOverflowCount)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.terminalOverflowCountMinimumScale)
            }
            .frame(maxWidth: Layout.terminalOverflowLabelWidth(at: scale))
        }
        .menuStyle(.button)
        .buttonStyle(IconButtonStyle(surface: .panel))
        .menuIndicator(.hidden)
        .tint(palette.secondaryLabel)
        .frame(width: scale.length(Layout.iconButtonSize), height: scale.length(Layout.iconButtonSize))
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityIdentifier(Self.accessibilityID)
        .help(label)
    }

    static let accessibilityID = "editor.tabs.overflow"
}
