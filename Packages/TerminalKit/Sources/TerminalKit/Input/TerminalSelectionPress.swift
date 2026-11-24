/// One left-button press on the SwiftTerm view, for copy on select (`KiteTerminalView+InputBehavior`): SwiftTerm has
/// no "selection finished" callback, so the press is followed from `mouseDown` to `mouseUp`.
struct TerminalSelectionPress: Equatable {
    /// Between `mouseDown` and `mouseUp`.
    var isPressed = false
    /// The press's click count: 2 selects a word, 3 a line (SwiftTerm's line selection reports no change).
    var clickCount = 0
    /// SwiftTerm reported a selection change during the press (a drag, a word, a Shift-click extension).
    var changedSelection = false

    /// The press selected text by itself: a drag or Shift-click that changed the selection, or a double or triple
    /// click. A plain click (which clears the selection) is not.
    var madeSelection: Bool {
        changedSelection || clickCount >= Self.wordClickCount
    }

    private static let wordClickCount = 2
}
