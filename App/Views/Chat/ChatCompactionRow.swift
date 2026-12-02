import SwiftUI

/// Where the conversation was compacted (CHATVIEW, design §5): a divider with its label; when Claude Code's summary is
/// known, the label toggles it under the divider.
struct ChatCompactionRow: View {
    let summary: String?
    let isExpanded: Bool
    let toggle: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
            HStack(spacing: scale.length(Layout.chatDividerSpacing)) {
                rule
                label
                rule
            }
            if isExpanded, let summary {
                Text(verbatim: summary)
                    .uiFont(Typography.chatSecondary)
                    .foregroundStyle(palette.secondaryLabel)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var label: some View {
        let text = ChatText.compacted(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        if summary != nil {
            Button(action: toggle) {
                HStack(spacing: scale.length(Layout.chatToolSpacing)) {
                    Image(systemName: isExpanded ? SymbolName.chatChevronExpanded : SymbolName.chatChevronCollapsed)
                    Text(verbatim: text)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .uiFont(Typography.chatSecondary)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize()
        } else {
            Text(verbatim: text)
                .uiFont(Typography.chatSecondary)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize()
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.chatHairline)
            .frame(maxWidth: .infinity)
    }
}
