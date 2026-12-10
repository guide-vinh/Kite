import AppKit
import SwiftUI

/// The menu bar panel's SwiftUI host (step 51): it takes the first click, so a click on a row acts at once even when
/// the panel's window is not key yet (no eaten click).
///
/// It reports its content's size (`fittingSize`), which places and sizes the panel: with no sizing option at all that
/// size is zero on macOS 27, and the panel then grew from the item's middle past the screen's right edge.
final class MenuBarSessionsHostingView: NSHostingView<AnyView> {
    required init(rootView: AnyView) {
        super.init(rootView: rootView)
        sizingOptions = [.intrinsicContentSize]
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }
}
