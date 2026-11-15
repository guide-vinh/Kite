import AppKit
import SwiftUI

/// Placed behind a rail tile (its frame is the tile's): shows `content` in the tile's hint panel while `isPresented`
/// (`ProjectRailHintPresenter`), hides it otherwise and when the tile goes away.
struct ProjectRailHintAnchor: NSViewRepresentable {
    let isPresented: Bool
    let gap: CGFloat
    let content: AnyView

    func makeCoordinator() -> ProjectRailHintPresenter {
        ProjectRailHintPresenter()
    }

    func makeNSView(context _: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        if isPresented {
            context.coordinator.show(content, beside: view, gap: gap)
        } else {
            context.coordinator.hide()
        }
    }

    static func dismantleNSView(_: NSView, coordinator: ProjectRailHintPresenter) {
        coordinator.hide()
    }
}
