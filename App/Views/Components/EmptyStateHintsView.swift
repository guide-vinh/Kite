import SwiftUI

/// The key cap hints of an empty state ("⇧⇧ Search everywhere   ⌘P Open file   ⌘O Open folder"): each cap from the
/// active keymap preset (`\.keymap`), then its 11.5 pt secondary label. A hint whose action has no key in the preset
/// is not shown. One row when it fits the panel; otherwise one hint per line (a narrow editor panel).
struct EmptyStateHintsView: View {
    let hints: [EmptyStateHint]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: scale.length(Layout.emptyStateItemGap)) {
                items
            }
            VStack(alignment: .leading, spacing: scale.length(Layout.emptyStateHintGap)) {
                items
            }
        }
    }

    private var items: some View {
        ForEach(hints) { hint in
            if let keyCap = hint.keyCapText(in: keymap) {
                HStack(spacing: scale.length(Layout.emptyStateHintGap)) {
                    KeyCapView(text: keyCap)
                    hint.title
                        .uiFont(Typography.keyCapHint)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
