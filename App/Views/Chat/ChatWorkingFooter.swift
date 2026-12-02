import SwiftUI

/// "Working · Bash" under the Chat list while the agent works (from the tab's agent facts).
struct ChatWorkingFooter: View {
    let status: ChatWorkingStatus

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.chatFooterSpacing)) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            Text(verbatim: ChatText.working(
                tool: status.tool, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.secondaryLabel)
        .padding(.horizontal, scale.length(Layout.chatHorizontalPadding))
        .padding(.vertical, scale.length(Layout.chatBarPadding))
        .accessibilityElement(children: .combine)
    }
}
