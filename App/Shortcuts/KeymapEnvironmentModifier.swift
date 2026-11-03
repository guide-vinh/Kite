import SwiftUI

/// Sets `\.keymap` from the shared keymap settings; reading `settings.keymap` in `body` makes SwiftUI re-render the
/// window's dependent views when the preset changes.
struct KeymapEnvironmentModifier: ViewModifier {
    let settings: KeymapSettingsViewModel

    func body(content: Content) -> some View {
        content.environment(\.keymap, settings.keymap)
    }
}
