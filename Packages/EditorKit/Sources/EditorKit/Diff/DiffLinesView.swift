import AppKit
import SwiftUI

/// The diff's lines: an AppKit view that draws only the visible rows, so it stays smooth at the largest diff git will
/// return. The text lives in `handle`; `onFocusChange` reports focus entering or leaving (its find bar included) and
/// `keyCommands` run while it has focus.
public struct DiffLinesView: NSViewRepresentable {
    private let handle: DiffViewHandle
    private let style: DiffViewStyle
    private let configuration: DiffViewConfiguration
    private let keyCommands: [EditorKeyCommand]
    private let onFocusChange: (@MainActor (Bool) -> Void)?

    public init(
        handle: DiffViewHandle,
        style: DiffViewStyle,
        configuration: DiffViewConfiguration,
        keyCommands: [EditorKeyCommand] = [],
        onFocusChange: (@MainActor (Bool) -> Void)? = nil
    ) {
        self.handle = handle
        self.style = style
        self.configuration = configuration
        self.keyCommands = keyCommands
        self.onFocusChange = onFocusChange
    }

    public func makeCoordinator() -> DiffLinesController {
        DiffLinesController(handle: handle, style: style, configuration: configuration)
    }

    public func makeNSView(context: Context) -> NSView {
        connect(context.coordinator)
        return context.coordinator.container
    }

    public func updateNSView(_: NSView, context: Context) {
        connect(context.coordinator)
        context.coordinator.update(handle: handle, style: style, configuration: configuration)
    }

    public static func dismantleNSView(_: NSView, coordinator: DiffLinesController) {
        coordinator.dismantle()
    }

    private func connect(_ controller: DiffLinesController) {
        controller.onFocusChange = onFocusChange
        controller.keyCommands = keyCommands
    }
}
