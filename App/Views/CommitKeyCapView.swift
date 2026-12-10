import SwiftUI

/// The key cap on a primary button (git spec §6, G04): the shortcut in white on a white@0.20 plate; on the disabled
/// button's neutral plate (UX2-24), in the disabled text colour on a `Separator` plate.
struct CommitKeyCapView: View {
    let shortcut: Shortcut
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Text(verbatim: shortcut.displayText())
            .uiFont(Typography.keyCapGlyph)
            .foregroundStyle(isEnabled ? palette.onSelection : palette.disabledLabel)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.commitKeyCapHorizontalPadding))
            .padding(.vertical, scale.length(Layout.commitKeyCapVerticalPadding))
            .background(plate, in: RoundedRectangle(cornerRadius: Layout.Radius.keyCap, style: .continuous))
            .accessibilityHidden(true)
    }

    private var plate: Color {
        isEnabled ? palette.onSelection.opacity(Layout.commitKeyCapOpacity) : palette.separator
    }
}
