import SwiftUI

/// A menu bar line's branch (step 52): an optional separator (" · " in a group header), then the branch, cut at its
/// end. It takes exactly the width it is offered and clips there (`MenuBarBranchLineLayout` offers 0 to hide it);
/// unconstrained, it is its own width. VoiceOver reads the row's or header's own label, not this.
struct MenuBarBranchText: View {
    let branch: String
    var separator: String?
    let font: FontToken
    let color: Color

    var body: some View {
        HStack(spacing: 0) {
            if let separator {
                Text(verbatim: separator)
                    .fixedSize()
            }
            Text(verbatim: branch)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .uiFont(font)
        .foregroundStyle(color)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
        .accessibilityHidden(true)
    }
}
