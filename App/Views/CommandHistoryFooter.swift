import SwiftUI

/// The Command History card's footer (FR-TERM-21), in the popup footer's look (`PopupFooterView`: a hairline, then
/// `CardBackground`): "Start a command with a space to keep it out of history." and the Clear History… button, which
/// asks before it deletes anything; no button (`clear` nil) with nothing to clear or when the error's message offers
/// it already (UX2-07, UX2-08).
struct CommandHistoryFooter: View {
    let clear: (@MainActor () -> Void)?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                Text(verbatim: CommandHistoryText.footer(bundle: bundle, locale: locale))
                    .uiFont(Typography.keyCapHint)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: scale.length(Layout.spacingMedium))
                if let clear {
                    Button(CommandHistoryText.clearButton(bundle: bundle, locale: locale), action: clear)
                        .buttonStyle(.link)
                        .uiFont(Typography.keyCapHint)
                        .fixedSize()
                }
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .frame(minHeight: scale.length(Layout.popupFooterHeight))
        }
        .background(palette.cardBackground)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
