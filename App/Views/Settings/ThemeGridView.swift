import SwiftUI

/// The six theme swatches (`ThemeSwatchView`) in one row of `Limits.themeGridColumns`. Each swatch is
/// keyboard-focusable:
/// Tab moves between them, the arrow keys move along the row, Space or Return picks the focused theme, a click picks
/// the clicked one.
struct ThemeGridView: View {
    @Binding var selection: ThemeID
    @FocusState private var focusedTheme: ThemeID?
    @Environment(\.uiScale) private var scale

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.fixed(cardWidth), spacing: scale.length(Layout.themeCardSpacing)),
            count: Limits.themeGridColumns
        )
    }

    /// The swatch plus the ring gap on both sides.
    private var cardWidth: CGFloat {
        scale.length(Layout.themeSwatchWidth) + 2 * Layout.themeSelectionRingGap
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: scale.length(Layout.themeCardSpacing)) {
            ForEach(ThemeID.allCases, id: \.self) { theme in
                ThemeSwatchView(theme: theme, isSelected: theme == selection)
                    .settingsFocusStop(label: Text(theme.displayNameKey, tableName: ThemeID.nameTable))
                    .focused($focusedTheme, equals: theme)
                    .onTapGesture {
                        select(theme)
                    }
                    .accessibilityAction {
                        select(theme)
                    }
            }
        }
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            move(press.key)
        }
        .onKeyPress(keys: [.space, .return]) { _ in
            guard let focusedTheme else {
                return .ignored
            }
            select(focusedTheme)
            return .handled
        }
    }

    private func select(_ theme: ThemeID) {
        selection = theme
        focusedTheme = theme
    }

    private func move(_ key: KeyEquivalent) -> KeyPress.Result {
        guard let current = focusedTheme, let direction = Self.direction(of: key) else {
            return .ignored
        }
        focusedTheme = ThemeGridNavigation.theme(from: current, moving: direction, columns: Limits.themeGridColumns)
        return .handled
    }

    private static func direction(of key: KeyEquivalent) -> ThemeGridNavigation.Direction? {
        switch key {
        case .leftArrow: .left
        case .rightArrow: .right
        case .upArrow: .up
        case .downArrow: .down
        default: nil
        }
    }
}
