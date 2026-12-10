import AppKit
import SwiftUI

/// Placed behind a rail tile (its frame is the tile's): shows `content` in the tile's hint panel while `isPresented`
/// (`ProjectRailHintPresenter`), hides it otherwise and when the tile goes away or is hidden (its project no longer
/// shown in the window, review A m1). `onHide` tells the tile, which then forgets the hover: a hidden tile gets no
/// hover exit.
struct ProjectRailHintAnchor: NSViewRepresentable {
    let isPresented: Bool
    let gap: CGFloat
    let content: AnyView
    var onHide: () -> Void = {}

    func makeCoordinator() -> ProjectRailHintPresenter {
        ProjectRailHintPresenter()
    }

    func makeNSView(context _: Context) -> ProjectRailHintAnchorView {
        ProjectRailHintAnchorView()
    }

    func updateNSView(_ view: ProjectRailHintAnchorView, context: Context) {
        let presenter = context.coordinator
        let onHide = onHide
        view.onHide = { [weak presenter] in
            presenter?.hide()
            Task { @MainActor in
                onHide() // After the update that hid the tile.
            }
        }
        if isPresented, !view.isHiddenOrHasHiddenAncestor {
            presenter.show(content, beside: view, gap: gap)
        } else {
            presenter.hide()
        }
    }

    static func dismantleNSView(_: ProjectRailHintAnchorView, coordinator: ProjectRailHintPresenter) {
        coordinator.hide()
    }
}
