import SwiftUI

/// The key cap hints of an empty state in one row ("⌘P Open file   ⌘O Open folder"): each cap from the active keymap
/// preset (`\.keymap`), then its 11.5 pt secondary label. A hint whose action has no key in the preset is not shown.
struct EmptyStateHintsView: View {
    let hints: [EmptyStateHint]
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        HStack(spacing: Layout.emptyStateItemGap) {
            ForEach(hints) { hint in
                if let keyCap = hint.keyCapText(in: keymap) {
                    HStack(spacing: Layout.emptyStateHintGap) {
                        KeyCapView(text: keyCap)
                        hint.title
                            .font(Typography.keyCapHint)
                            .foregroundStyle(palette.secondaryLabel)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
