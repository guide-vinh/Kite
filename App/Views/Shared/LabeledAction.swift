import SwiftUI

/// A button's title, optional SF Symbol and action, passed to shared components (empty-state action, banner
/// dismiss). The title doubles as the accessibility label.
struct LabeledAction {
    let title: Text
    let systemImage: String?
    /// `false` shows the button disabled.
    let isEnabled: Bool
    let perform: @MainActor () -> Void

    init(
        title: Text,
        systemImage: String? = nil,
        isEnabled: Bool = true,
        perform: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isEnabled = isEnabled
        self.perform = perform
    }
}
