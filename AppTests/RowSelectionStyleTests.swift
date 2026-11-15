@testable import Kite
import SwiftUI
import Testing

/// The Kite Sky selection look follows AppKit's rule: emphasized (SelectionFill, white text) only when the row is
/// selected in the focused list of the key window; otherwise a selected row is the unfocused chip.
struct RowSelectionStyleTests {
    @Test(arguments: [
        (false, false, false, RowSelectionStyle.none),
        (false, true, true, .none),
        (true, true, true, .focused),
        (true, false, true, .unfocused),
        (true, true, false, .unfocused),
        (true, false, false, .unfocused),
    ])
    func styleFollowsSelectionFocusAndKeyWindow(
        isSelected: Bool, isListFocused: Bool, isWindowKey: Bool, expected: RowSelectionStyle
    ) {
        let style = RowSelectionStyle(isSelected: isSelected, isListFocused: isListFocused, isWindowKey: isWindowKey)
        #expect(style == expected)
    }

    /// Floating Glass (handoff item 7): hover `HoverFill`; focused `SelectionFill`; unfocused the `PressedFill` chip
    /// with `PanelStroke` and the chip shadow. `SelectionUnfocused` is drawn in lists only as High Contrast's unfocused
    /// chip (UX2-52).
    @Test func plates() {
        let theme = ThemeID.kiteSky
        #expect(RowSelectionStyle.none.fill(isHovered: false, theme: theme) == nil)
        #expect(RowSelectionStyle.none.fill(isHovered: true, theme: theme) == .hoverFill)
        #expect(RowSelectionStyle.focused.fill(isHovered: true, theme: theme) == .selectionFill)
        #expect(RowSelectionStyle.unfocused.fill(isHovered: false, theme: theme) == .pressedFill)
        #expect(RowSelectionStyle.unfocused.castsShadow)
        #expect(!RowSelectionStyle.focused.castsShadow)
        for theme in ThemeID.allCases where theme != .highContrast {
            for style in [RowSelectionStyle.none, .focused, .unfocused] {
                for hovered in [false, true] {
                    #expect(style.fill(isHovered: hovered, theme: theme) != .selectionUnfocused)
                }
            }
        }
        for theme in ThemeID.allCases {
            for isDark in [false, true] {
                #expect(RowSelectionStyle.unfocused.edge(theme: theme, isDark: isDark) == .panelStroke)
                #expect(RowSelectionStyle.none.edge(theme: theme, isDark: isDark) == nil)
            }
        }
    }

    /// Q4: the focused fill gets a 1 pt `PanelStroke` only in Kite Sky dark and in High Contrast.
    @Test func focusedEdgeInEveryDarkThemeAndHighContrast() {
        for theme in ThemeID.allCases {
            for isDark in [false, true] {
                let expected = isDark || theme == .highContrast
                let edge = RowSelectionStyle.focused.edge(theme: theme, isDark: isDark)
                #expect(edge == (expected ? .panelStroke : nil), "\(theme) dark: \(isDark)")
            }
        }
    }

    /// UX2-52: in High Contrast the unfocused chip is the tinted `SelectionUnfocused` (opaque, no base), so it is not
    /// mistaken for the grey hover plate; the hover and focused plates do not change.
    @Test func highContrastUnfocusedChipIsTinted() {
        let theme = ThemeID.highContrast
        #expect(RowSelectionStyle.unfocused.fill(isHovered: false, theme: theme) == .selectionUnfocused)
        #expect(RowSelectionStyle.unfocused.fill(isHovered: false, theme: theme) != RowSelectionStyle.none.fill(
            isHovered: true, theme: theme
        ))
        #expect(RowSelectionStyle.unfocused.base(theme: theme) == nil)
        #expect(RowSelectionStyle.none.fill(isHovered: true, theme: theme) == .hoverFill)
        #expect(RowSelectionStyle.focused.fill(isHovered: false, theme: theme) == .selectionFill)
    }

    @Test func onlyTheFocusedSelectionRaisesProminence() {
        #expect(RowSelectionStyle.focused.prominence == .increased)
        #expect(RowSelectionStyle.unfocused.prominence == .standard)
        #expect(RowSelectionStyle.none.prominence == .standard)
    }
}
