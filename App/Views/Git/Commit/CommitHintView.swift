import AppKit
import SwiftUI

/// The hint "Summary, then a blank line and details" (git spec §6): up to `Limits.commitHintLines` lines, because the
/// default sidebar is narrower than the sentence. A hint that needs more drops whole: it is never truncated. The
/// message field shows it as its one placeholder, in the summary's font (UX2-25: the field showed "Commit message" at
/// the top and this hint at the bottom at once).
struct CommitHintView: View {
    var font: FontToken = Typography.commitHint
    /// Shown on one line when the hint does not fit (review B-m8: at a large text size or in Vietnamese in a narrow
    /// sidebar, the empty field showed no placeholder at all); `nil` drops to nothing.
    var fallback: LocalizedStringKey?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        CommitHintLayout(maxHeight: maxHeight) {
            ViewThatFits(in: .vertical) {
                Text("git.commit.hint", tableName: "Git")
                    .uiFont(font)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                if let fallback {
                    Text(fallback, tableName: "Git")
                        .uiFont(font)
                        .foregroundStyle(palette.secondaryLabel)
                        .lineLimit(1)
                }
                Color.clear
                    .frame(width: 0, height: 0)
            }
        }
    }

    private var maxHeight: CGFloat {
        let nsFont = NSFont.systemFont(ofSize: scale.textSize(font.size))
        let lines = CGFloat(Limits.commitHintLines) + Layout.commitHintHeightSlackLines
        return NSLayoutManager().defaultLineHeight(for: nsFont) * lines
    }
}
