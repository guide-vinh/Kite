import SwiftUI

/// A list row's Kite Sky selection: a rounded fill inset from the sidebar edges (`SelectionFill` when focused,
/// `SelectionUnfocused` otherwise). Used as the row's `listRowBackground`, which AppKit layers above the native
/// selection view; the inset and radius are within the native pill's, so the native fill never shows around it.
struct SelectionBackgroundView: View {
    let style: RowSelectionStyle
    @Environment(\.palette) private var palette

    var body: some View {
        if let fill {
            RoundedRectangle(cornerRadius: Layout.insetCornerRadius, style: .continuous)
                .fill(fill)
                .padding(.horizontal, Layout.selectionHorizontalInset)
                .accessibilityHidden(true)
        } else {
            palette.clear
        }
    }

    private var fill: Color? {
        switch style {
        case .none: nil
        case .focused: palette.selectionFill
        case .unfocused: palette.selectionUnfocused
        }
    }
}
