import SwiftUI

/// The tree's indent guides for a row at `depth`: one 1 pt `TreeIndentGuide` line per ancestor level, centred under
/// that ancestor's disclosure chevron and spanning the full row height, so the lines of adjacent rows join up.
struct TreeIndentGuidesView: View {
    let depth: Int
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(0 ..< depth, id: \.self) { level in
                palette.treeIndentGuide
                    .frame(width: Layout.treeIndentGuideWidth)
                    .offset(x: TreeIndentGuide.offset(level: level))
            }
        }
        .frame(maxHeight: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}
