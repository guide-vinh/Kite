import SwiftUI

/// The note over the Command History list (FR-TERM-21), e.g. "Recording is off": an info glyph and one secondary
/// line on `CardBackground`, under a hairline.
struct CommandHistoryNoteRow: View {
    let text: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                Image(systemName: SymbolName.commandHistoryNote)
                    .uiFont(Typography.popupRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                Text(verbatim: text)
                    .uiFont(Typography.popupRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .padding(.vertical, scale.length(Layout.spacingMedium))
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
        }
        .background(palette.cardBackground)
        .accessibilityElement(children: .combine)
    }
}
