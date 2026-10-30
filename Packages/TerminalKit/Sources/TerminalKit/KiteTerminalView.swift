import AppKit
import SwiftTerm

/// SwiftTerm's `LocalProcessTerminalView` with two `NSTextInputClient` fixes (vendor code untouched; SwiftTerm
/// v1.19.0 `MacTerminalView.swift` `insertText(_:replacementRange:isPaste:)`):
/// - SwiftTerm only handles `string as? NSString`; an `NSAttributedString` (which input methods may pass) was
///   silently dropped. It is inserted as its plain string.
/// - SwiftTerm ignores `replacementRange`, so Press-and-Hold ("a", then pick "â") sent "aâ". A range that ends at
///   the cursor now sends that many Backspaces first, through SwiftTerm's own Backspace encoding for the current
///   keyboard mode (see `TextInputReplacement`).
/// Typed text is never logged.
final class KiteTerminalView: LocalProcessTerminalView {
    override func insertText(_ string: Any, replacementRange: NSRange) {
        let text: Any = (string as? NSAttributedString)?.string ?? string
        let deletions = TextInputReplacement.backspaceCount(
            replacement: replacementRange,
            selection: selectedRange(),
            hasMarkedText: hasMarkedText()
        )
        for _ in 0 ..< deletions {
            doCommand(by: #selector(deleteBackward(_:)))
        }
        super.insertText(text, replacementRange: replacementRange)
    }
}
