/// Limits of the sheets' default and cancel buttons for accessibility (A11Y, `SheetAccessibilityButtonsView`).
extension Limits {
    /// Looks for a sheet's buttons before it gives up (`Timing.sheetAccessibilityButtonsRetry` apart: two seconds).
    static let sheetAccessibilityButtonsAttempts = 20
    /// Accessibility elements one look visits at most (a sheet has a few dozen).
    static let sheetAccessibilityButtonsVisitedElements = 2000
}
