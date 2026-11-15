import SwiftUI

/// A list row's plate on the glass, as `RowSelectionStyle` says: the hover plate, the focused `SelectionFill` or the
/// unfocused chip (`PressedFill` on its opaque `ChipFill` base; High Contrast: `SelectionUnfocused`), radius 6, inset
/// from the sidebar edges, with its edge and shadow. Used as the row's `listRowBackground`, which AppKit layers above
/// the native selection view; the inset and radius are within the native pill's, and every selected plate is opaque,
/// so the native fill never shows around or through it.
struct SelectionBackgroundView: View {
    let style: RowSelectionStyle
    var isHovered = false
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let fill = style.fill(isHovered: isHovered, theme: palette.theme) {
            shape
                .fill(palette.asset(fill))
                .background { base }
                .overlay { edge }
                .shadow(
                    color: style.castsShadow ? palette.chipShadow : palette.clear,
                    radius: Elevation.chip.layerRadius,
                    y: Elevation.chip.offsetY
                )
                .padding(.horizontal, Layout.selectionHorizontalInset)
                .accessibilityHidden(true)
        } else {
            palette.clear
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.row, style: .continuous)
    }

    @ViewBuilder private var base: some View {
        if let base = style.base(theme: palette.theme) {
            shape.fill(palette.asset(base))
        }
    }

    @ViewBuilder private var edge: some View {
        if let edge = style.edge(theme: palette.theme, isDark: colorScheme == .dark) {
            shape.strokeBorder(palette.asset(edge), lineWidth: Layout.panelStrokeWidth)
        }
    }
}
