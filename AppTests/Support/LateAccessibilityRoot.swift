import SwiftUI

/// A window root whose environment reports accessibility off until `assistive` turns on, as a project window's
/// environment does when an assistive app first asks for its children after the window opened (AXSLOT).
struct LateAccessibilityRoot<Content: View>: View {
    let assistive: AssistiveSwitch
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack { content() }
            .environment(\.accessibilityEnabled, assistive.isOn)
    }
}
