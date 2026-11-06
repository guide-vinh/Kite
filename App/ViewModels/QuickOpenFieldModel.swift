/// What the Quick Open card's field (`QuickOpenField`) drives: Quick Open / Recent Files (`QuickOpenViewModel`), Go
/// to Line (`GoToLineViewModel`) and Search Everywhere (`SearchEverywhereViewModel`). ↑/↓ move the selection, Return
/// confirms, Esc dismisses, Tab / ⇧Tab switch tabs where the card has them.
@MainActor
protocol QuickOpenFieldModel: AnyObject {
    var query: String { get set }
    func moveSelection(by delta: Int)
    func confirm()
    func dismiss()
    /// Tab (`+1`) / ⇧Tab (`-1`); `false` when the card has no tabs (the key then moves the focus as usual).
    func switchTab(by delta: Int) -> Bool
    /// ⌘↩; `false` when the card has no use for it (the key then goes on to the menu).
    func confirmAlternate() -> Bool
    /// ⌘⌫ (`deleteToBeginningOfLine:`): `true` when the card used the key on its selected row; `false` (the default)
    /// keeps its text meaning, delete to the start of the line.
    func deleteToBeginningOfLine() -> Bool
}

extension QuickOpenFieldModel {
    func switchTab(by _: Int) -> Bool {
        false
    }

    func confirmAlternate() -> Bool {
        false
    }

    func deleteToBeginningOfLine() -> Bool {
        false
    }
}
