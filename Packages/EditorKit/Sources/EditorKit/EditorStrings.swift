import Foundation

/// EditorKit's user-facing strings (`Resources/Localizable.xcstrings`, English + Vietnamese).
enum EditorStrings {
    static let textViewKey = "editor.accessibility.textView"
    static let lineNumbersKey = "editor.accessibility.lineNumbers"

    /// Accessibility label of the code text view.
    static var textView: String {
        String(localized: "editor.accessibility.textView", bundle: .module)
    }

    /// Accessibility label of a diff's text.
    static var diffText: String {
        String(localized: "editor.accessibility.diffText", bundle: .module)
    }

    /// Accessibility label of the line-number gutter.
    static var lineNumbers: String {
        String(localized: "editor.accessibility.lineNumbers", bundle: .module)
    }
}
