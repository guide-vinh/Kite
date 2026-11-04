/// What the Quick Open card's field (`QuickOpenField`) drives: Quick Open / Recent Files (`QuickOpenViewModel`) and Go
/// to Line (`GoToLineViewModel`). ↑/↓ move the selection, Return confirms, Esc dismisses.
@MainActor
protocol QuickOpenFieldModel: AnyObject {
    var query: String { get set }
    func moveSelection(by delta: Int)
    func confirm()
    func dismiss()
}
