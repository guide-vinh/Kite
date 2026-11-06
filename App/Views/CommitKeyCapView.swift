import SwiftUI

/// The key cap on a primary button (git spec §6, G04): the shortcut in white on a white@0.20 plate.
struct CommitKeyCapView: View {
    let shortcut: Shortcut
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: shortcut.displayText())
            .uiFont(Typography.keyCapGlyph)
            .foregroundStyle(palette.onSelection)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.commitKeyCapHorizontalPadding))
            .padding(.vertical, scale.length(Layout.commitKeyCapVerticalPadding))
            .background(
                palette.onSelection.opacity(Layout.commitKeyCapOpacity),
                in: RoundedRectangle(cornerRadius: Layout.Radius.keyCap, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
