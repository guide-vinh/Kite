import Foundation

/// The terminal view's accessibility strings (`Resources/Localizable.xcstrings`, English + Vietnamese; brief T15).
/// The role description is the system's (`.textArea`).
enum TerminalAccessibilityStrings {
    /// Every key of the catalog this type uses (the localization test checks the catalog against all key lists).
    static let keys = ["terminal.accessibility.label"]

    /// The view's label: "Terminal".
    static var label: String {
        String(localized: "terminal.accessibility.label", defaultValue: "Terminal", bundle: .module)
    }
}
