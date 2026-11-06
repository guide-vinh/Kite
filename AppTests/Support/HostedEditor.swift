import AppKit
import EditorKit
@testable import Kite
import SwiftUI

/// The real `CodeEditorView` for an open document, hosted in an offscreen window, so tests type and select text the
/// way the keyboard does (EditorKit keeps its text view internal; it is found in the view hierarchy).
@MainActor
final class HostedEditor {
    static let size = NSSize(width: 700, height: 400)

    let window: NSWindow
    let textView: NSTextView

    init?(document: EditorDocument, editor: EditorViewModel) {
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        let view = CodeEditorView(
            buffer: document.buffer,
            configuration: editor.configuration(for: document, palette: palette)
        )
        window = HostingWindowFactory.makeWindow(with: view, size: Self.size)
        window.displayIfNeeded()
        guard let contentView = window.contentView, let textView = Self.firstTextView(in: contentView) else {
            return nil
        }
        self.textView = textView
    }

    /// Types `text` at the caret, then ends the event's undo group (as a turn of the run loop after a key press).
    func type(_ text: String) {
        textView.insertText(text, replacementRange: textView.selectedRange())
        RunLoop.main.run(mode: .default, before: Date())
    }

    func close() {
        window.close()
    }

    /// The first text view under `view` (depth first): the editor's, in a window showing one editor. The commit
    /// message's text view in the Changes panel is no editor.
    static func firstTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView, !(textView is CommitTextView) {
            return textView
        }
        for subview in view.subviews {
            if let found = firstTextView(in: subview) {
                return found
            }
        }
        return nil
    }
}
