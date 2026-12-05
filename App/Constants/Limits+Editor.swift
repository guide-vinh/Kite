/// Bounds of the editor settings.
extension Limits {
    /// Columns per tab stop the Settings > Editor stepper allows (`AppSettings.editorTabWidth`, AUDIT3 ST16).
    static let editorTabWidthRange = 1 ... 16
    /// One click of the tab width stepper.
    static let editorTabWidthStep = 1
}
