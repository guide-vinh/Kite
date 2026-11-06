import SwiftUI

/// The line under the bar after a commit (git spec §6, G08): `checkmark.circle` and the text in `StatusAddedText`.
struct CommitSuccessLineView: View {
    let success: CommitSuccess
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.commitLineGap)) {
            Image(systemName: SymbolName.commitSuccess)
                .uiFont(Typography.commitSuccessGlyph)
                .accessibilityHidden(true)
            CommitSuccessTextView(success: success)
            Spacer(minLength: 0)
        }
        .foregroundStyle(palette.asset(.statusAddedText))
        .frame(height: scale.length(Layout.commitLineHeight))
    }
}
