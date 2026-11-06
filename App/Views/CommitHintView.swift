import AppKit
import SwiftUI

/// The hint in the field's meta row (git spec §6): up to `Limits.commitHintLines` lines, because the default sidebar is
/// narrower than the sentence. A hint that needs more drops whole: it is never truncated.
struct CommitHintView: View {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        CommitHintLayout(maxHeight: maxHeight) {
            ViewThatFits(in: .vertical) {
                Text("git.commit.hint", tableName: "Git")
                    .uiFont(Typography.commitHint)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                Color.clear
                    .frame(width: 0, height: 0)
            }
        }
    }

    private var maxHeight: CGFloat {
        let font = NSFont.systemFont(ofSize: scale.textSize(Typography.commitHint.size))
        let lines = CGFloat(Limits.commitHintLines) + Layout.commitHintHeightSlackLines
        return NSLayoutManager().defaultLineHeight(for: font) * lines
    }
}
