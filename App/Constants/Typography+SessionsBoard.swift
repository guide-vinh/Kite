/// Text of the sessions board (G3); its rows use the menu bar row's tokens (`Typography+MenuBar`). All follow the UI
/// text size (`.uiFont(_:)`).
extension Typography {
    /// A row's Review button.
    static let sessionsBoardReview = FontToken(size: TypeRamp.secondary, weight: .medium)
    /// The card form's title.
    static let sessionsBoardTitle = FontToken(size: TypeRamp.body, weight: .semibold)
    /// The empty state.
    static let sessionsBoardEmpty = FontToken(size: TypeRamp.secondary)
}
