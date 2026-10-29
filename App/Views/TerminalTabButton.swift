import SwiftUI

/// One terminal tab in the tab bar: the session title (follows the shell's title) and a close button.
struct TerminalTabButton: View {
    let tab: TerminalTab
    let isSelected: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: Layout.terminalTabSpacing) {
            Text(verbatim: tab.title)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isSelected ? .primary : .secondary)
            Button(action: onClose) {
                Image(systemName: SymbolName.dismiss)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("terminal.menu.closeTab", tableName: "Terminal"))
            .help(Text("terminal.menu.closeTab", tableName: "Terminal"))
        }
        .padding(.horizontal, Layout.terminalTabHorizontalPadding)
        .padding(.vertical, Layout.terminalTabVerticalPadding)
        .frame(maxWidth: Layout.terminalTabMaxWidth)
        .background {
            RoundedRectangle(cornerRadius: Layout.terminalTabCornerRadius)
                .fill(isSelected ? Color.accentColor.opacity(Layout.terminalSelectedTabTintOpacity) : Color.clear)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onSelect)
        .accessibilityAction(named: Text("terminal.menu.closeTab", tableName: "Terminal"), onClose)
    }
}
