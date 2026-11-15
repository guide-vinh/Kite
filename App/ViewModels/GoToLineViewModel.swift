import Foundation
import Observation

/// Go to Line (⌘L): the small card's field. Return with `N` or `N:C` (`LineColumnQuery`) closes the card and moves the
/// active editor's caret there (`onGoTo`; the editor clamps a line past the end to the last line and focuses itself).
/// Other text keeps the card open and shows a hint. Esc or a click outside closes it and gives the editor its focus
/// back (`onCancel`).
@MainActor
@Observable
final class GoToLineViewModel: QuickOpenFieldModel {
    private(set) var isPresented = false
    /// The field's text; editing it clears the hint.
    var query = "" {
        didSet {
            if query != oldValue {
                isInvalid = false
            }
        }
    }

    /// Return was pressed on text that is not a line number.
    private(set) var isInvalid = false
    /// The number of lines of the file the card was shown for (the card's range hint).
    private(set) var lineCount = 1

    /// The line under the field: the range, the invalid-text hint, or the past-the-end hint while typing (UX2-55).
    var hint: GoToLineHint {
        GoToLineHint(query: query, isInvalid: isInvalid, lineCount: lineCount)
    }

    /// Moves the active editor's caret to the target (set by the workspace).
    @ObservationIgnored var onGoTo: (@MainActor (LineColumnQuery) -> Void)?
    /// The card closed without going anywhere (set by the workspace: the editor takes its focus back).
    @ObservationIgnored var onCancel: (@MainActor () -> Void)?

    /// Shows the card with an empty field for a file of `lineCount` lines.
    func present(lineCount: Int) {
        self.lineCount = max(1, lineCount)
        query = ""
        isInvalid = false
        isPresented = true
    }

    /// Esc or a click outside the card.
    func dismiss() {
        guard isPresented else { return }
        isPresented = false
        onCancel?()
    }

    /// Return: goes to the typed line (and column), or shows the hint.
    func confirm() {
        guard let target = LineColumnQuery(query) else {
            isInvalid = true
            return
        }
        isPresented = false
        onGoTo?(target)
    }

    /// The card has no rows: ↑/↓ do nothing.
    func moveSelection(by _: Int) {}
}
