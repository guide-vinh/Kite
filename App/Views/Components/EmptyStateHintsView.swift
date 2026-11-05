import SwiftUI

/// The key cap hints of an empty state in one row ("⌘P Open file   ⌘O Open folder"): each cap from
/// `ShortcutRegistry`, then its 11.5 pt secondary label.
struct EmptyStateHintsView: View {
    let hints: [EmptyStateHint]
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.emptyStateItemGap) {
            ForEach(hints) { hint in
                HStack(spacing: Layout.emptyStateHintGap) {
                    KeyCapView(text: hint.keyCapText)
                    hint.title
                        .font(Typography.keyCapHint)
                        .foregroundStyle(palette.secondaryLabel)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
