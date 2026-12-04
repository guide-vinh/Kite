import SwiftUI

/// One keyboard stop in Settings that the accessibility API sees as one labelled element (AUDIT3 ST15 / KB2). The only
/// place in `Views/Settings` that calls `.focusable()` (guarded by `scripts/check-app-sources.py`, SettingsFocusStop).
///
/// A bare `.focusable()` wrapper is no accessibility element of its own, so AppKit reported the nearest element around
/// it as the focused one: the row's unlabelled group, or nothing at all (a segmented control's
/// `accessibilityRepresentation` replaces the wrapper's subtree, so the focus pointed into a node that does not
/// exist). Here the focus wrapper is an element that contains the control's own representation (a switch, a picker,
/// a swatch) and carries `label` and, when given, `value`, so a Tab stop always lands on something named.
struct SettingsFocusStop: ViewModifier {
    let label: Text
    var value: Text?

    func body(content: Content) -> some View {
        content
            .focusable()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .modifier(OptionalAccessibilityValue(value: value))
    }
}

/// `.accessibilityValue` only when there is one (an empty value would still be announced).
private struct OptionalAccessibilityValue: ViewModifier {
    let value: Text?

    func body(content: Content) -> some View {
        if let value {
            content.accessibilityValue(value)
        } else {
            content
        }
    }
}

extension View {
    /// This view is one labelled Settings keyboard stop (`SettingsFocusStop`).
    func settingsFocusStop(label: Text, value: Text? = nil) -> some View {
        modifier(SettingsFocusStop(label: label, value: value))
    }
}
