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
    /// with `PanelStroke` and the chip shadow. `SelectionUnfocused` is never drawn in lists.
    @Test func plates() {
        #expect(RowSelectionStyle.none.fill(isHovered: false) == nil)
        #expect(RowSelectionStyle.none.fill(isHovered: true) == .hoverFill)
        #expect(RowSelectionStyle.focused.fill(isHovered: true) == .selectionFill)
        #expect(RowSelectionStyle.unfocused.fill(isHovered: false) == .pressedFill)
        #expect(RowSelectionStyle.unfocused.castsShadow)
        #expect(!RowSelectionStyle.focused.castsShadow)
        for style in [RowSelectionStyle.none, .focused, .unfocused] {
            for hovered in [false, true] {
                #expect(style.fill(isHovered: hovered) != .selectionUnfocused)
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
    @Test func focusedEdgeOnlyInKiteSkyDarkAndHighContrast() {
        for theme in ThemeID.allCases {
            for isDark in [false, true] {
                let expected = theme == .highContrast || (theme == .kiteSky && isDark)
                let edge = RowSelectionStyle.focused.edge(theme: theme, isDark: isDark)
                #expect(edge == (expected ? .panelStroke : nil), "\(theme) dark: \(isDark)")
            }
        }
    }

    @Test func onlyTheFocusedSelectionRaisesProminence() {
        #expect(RowSelectionStyle.focused.prominence == .increased)
        #expect(RowSelectionStyle.unfocused.prominence == .standard)
        #expect(RowSelectionStyle.none.prominence == .standard)
    }
}
