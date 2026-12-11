import SwiftUI

/// `FileOpenDropView` over or behind a view. `onDrop` `nil`: it takes nothing.
struct FileOpenDropArea: NSViewRepresentable {
    let onHover: @MainActor (Bool) -> Void
    let onDrop: (@MainActor ([URL]) -> Void)?

    func makeNSView(context _: Context) -> FileOpenDropView {
        FileOpenDropView()
    }

    func updateNSView(_ view: FileOpenDropView, context _: Context) {
        view.onHover = onHover
        view.onDrop = onDrop
    }
}
