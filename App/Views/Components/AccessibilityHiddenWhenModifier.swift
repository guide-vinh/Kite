import SwiftUI

/// Hides the content from accessibility only while `isHidden`; otherwise adds nothing. `accessibilityHidden(false)`
/// is not neutral: it un-hides what the content hid itself (the empty state's decorative glyph then reads "Plain Text
/// Document", AUDITBASIC 6), so the modifier is applied only when hiding.
struct AccessibilityHiddenWhenModifier: ViewModifier {
    let isHidden: Bool

    func body(content: Content) -> some View {
        if isHidden {
            content.accessibilityHidden(true)
        } else {
            content
        }
    }
}

extension View {
    /// `accessibilityHidden(true)` while `isHidden`, nothing otherwise (`AccessibilityHiddenWhenModifier`).
    func accessibilityHidden(when isHidden: Bool) -> some View {
        modifier(AccessibilityHiddenWhenModifier(isHidden: isHidden))
    }
}
