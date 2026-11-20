import AppKit
import SwiftUI

/// The menu bar panel's SwiftUI host (step 51): it takes the first click, so a click on a row acts at once even when
/// the panel's window is not key yet (no eaten click).
final class MenuBarSessionsHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }
}
