import AppKit
import SwiftUI

/// The image preview's scrolling canvas (UX2-57): SwiftUI `content` (the image on its backdrop, `extent` large,
/// filling whatever size it is given) in an `ImagePanScrollView`, so the scrollers show whenever the image is larger
/// than the pane and a drag pans it. A pinch reports its factor through `onMagnify`.
struct ImagePanView<Content: View>: NSViewRepresentable {
    let extent: CGSize
    let onMagnify: @MainActor (Double) -> Void
    let content: Content

    func makeNSView(context _: Context) -> ImagePanScrollView {
        let scrollView = ImagePanScrollView(frame: .zero)
        let document = ImagePanDocumentView(frame: .zero)
        let host = NSHostingView(rootView: content)
        host.sizingOptions = [] // The document sets the size.
        host.autoresizingMask = [.width, .height]
        document.addSubview(host)
        scrollView.documentView = document
        update(scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: ImagePanScrollView, context _: Context) {
        update(scrollView)
    }

    private func update(_ scrollView: ImagePanScrollView) {
        guard let document = scrollView.documentView as? ImagePanDocumentView,
              let host = document.subviews.first as? NSHostingView<Content>
        else { return }
        document.onMagnify = onMagnify
        host.rootView = content
        scrollView.contentExtent = extent
        host.frame = document.bounds
    }
}
