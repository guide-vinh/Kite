/// Durations of the sheets' default and cancel buttons for accessibility (A11Y, `SheetAccessibilityButtonsView`).
extension Timing {
    /// Between two looks for a sheet's buttons in its accessibility tree: SwiftUI builds the tree after the sheet's
    /// first layout, so the first look can come too early.
    static let sheetAccessibilityButtonsRetry: Duration = .milliseconds(100)
}
