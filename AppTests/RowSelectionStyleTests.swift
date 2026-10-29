@testable import Kite
import SwiftUI
import Testing

/// The Kite Sky selection look follows AppKit's rule: emphasized (SelectionFill, white text) only when the row is
/// selected in the focused list of the key window; otherwise a selected row uses SelectionUnfocused.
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

    @Test func onlyTheFocusedSelectionRaisesProminence() {
        #expect(RowSelectionStyle.focused.prominence == .increased)
        #expect(RowSelectionStyle.unfocused.prominence == .standard)
        #expect(RowSelectionStyle.none.prominence == .standard)
    }
}
