import SwiftUI

/// Send to Coordinator… as a named VoiceOver action of a sessions board row (G9), only while it is enabled.
struct SendToCoordinatorAction: ViewModifier {
    let entry: HubHandoffMenuEntry?
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        if let entry, entry.isEnabled {
            content.accessibilityAction(named: Text(verbatim: HubHandoffText.menuItem(
                bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))) {
                entry.action()
            }
        } else {
            content
        }
    }
}
