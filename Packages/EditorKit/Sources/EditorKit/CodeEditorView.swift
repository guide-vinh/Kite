import AppKit
import SwiftUI

/// The native code editor: an `NSTextView` (TextKit 1) in a scroll view with a line-number gutter, current-line
/// band, tab/indent handling, undo, find bar and incremental syntax highlighting.
///
/// The text lives in `buffer`, so SwiftUI updates never copy it; pass a different buffer to show another document.
/// `onFocusChange` reports keyboard focus entering (`true`) or leaving (`false`) the editor, its find bar included;
/// `keyCommands` are key combinations the editor handles while it has focus.
public struct CodeEditorView: NSViewRepresentable {
    private let buffer: EditorBuffer
    private let configuration: EditorConfiguration
    private let onFocusChange: (@MainActor (Bool) -> Void)?
    private let keyCommands: [EditorKeyCommand]

    public init(
        buffer: EditorBuffer,
        configuration: EditorConfiguration,
        keyCommands: [EditorKeyCommand] = [],
        onFocusChange: (@MainActor (Bool) -> Void)? = nil
    ) {
        self.buffer = buffer
        self.configuration = configuration
        self.keyCommands = keyCommands
        self.onFocusChange = onFocusChange
    }

    public func makeCoordinator() -> EditorController {
        EditorController(buffer: buffer, configuration: configuration)
    }

    public func makeNSView(context: Context) -> NSScrollView {
        connect(context.coordinator)
        return context.coordinator.scrollView
    }

    public func updateNSView(_: NSScrollView, context: Context) {
        connect(context.coordinator)
        context.coordinator.update(buffer: buffer, configuration: configuration)
    }

    public static func dismantleNSView(_: NSScrollView, coordinator: EditorController) {
        coordinator.detach()
    }

    private func connect(_ controller: EditorController) {
        controller.onFocusChange = onFocusChange
        controller.textView.keyCommands = keyCommands
    }
}
