import AppKit
import SwiftUI

/// The native code editor: an `NSTextView` (TextKit 1) in a scroll view with a line-number gutter, current-line
/// band, tab/indent handling, undo, find bar and incremental syntax highlighting.
///
/// The text lives in `buffer`, so SwiftUI updates never copy it; pass a different buffer to show another document.
public struct CodeEditorView: NSViewRepresentable {
    private let buffer: EditorBuffer
    private let configuration: EditorConfiguration

    public init(buffer: EditorBuffer, configuration: EditorConfiguration) {
        self.buffer = buffer
        self.configuration = configuration
    }

    public func makeCoordinator() -> EditorController {
        EditorController(buffer: buffer, configuration: configuration)
    }

    public func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.scrollView
    }

    public func updateNSView(_: NSScrollView, context: Context) {
        context.coordinator.update(buffer: buffer, configuration: configuration)
    }

    public static func dismantleNSView(_: NSScrollView, coordinator: EditorController) {
        coordinator.detach()
    }
}
