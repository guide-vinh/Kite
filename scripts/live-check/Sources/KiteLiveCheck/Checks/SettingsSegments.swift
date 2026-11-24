import ApplicationServices
import Foundation
import LiveCheckCore

/// The Settings segmented controls in Accessibility (read-only). `SettingsSegmentedControl` draws its own track and
/// hands Accessibility a stand-in, `.accessibilityRepresentation { Picker(…).pickerStyle(.segmented) }`: radio buttons
/// named by their option. A SwiftUI stand-in names its elements by `AXDescription` (as every SwiftUI button the
/// harness presses), not always by `AXTitle`, and its picker label is not always on the group, so an option is found
/// by title or label, and a picker by the options it holds when no group carries its label (LC2: "Settings picker
/// Text size" and the radio "Current window" were not found by label/title alone).
@MainActor
enum SettingsSegments {
    /// The option `name`: a radio button titled or labelled so.
    static func option(_ name: String, under root: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(role: kAXRadioButtonRole, title: name), under: root)
            ?? AXSearch.first(AXQuery(role: kAXRadioButtonRole, label: name), under: root)
    }

    /// The nearest element holding a radio button for every one of `options` among its children or grandchildren.
    static func group(holding options: [String], under root: AXElement) -> AXElement? {
        guard let first = options.first, let start = option(first, under: root) else { return nil }
        var current = start.element(kAXParentAttribute)
        var steps = 0
        while let candidate = current, steps < Limits.segmentGroupSearchDepth {
            if options.allSatisfy({ option($0, under: candidate) != nil }) {
                return candidate
            }
            current = candidate.element(kAXParentAttribute)
            steps += 1
        }
        return nil
    }

    /// The radio buttons under `group`, in order.
    static func options(in group: AXElement) -> [AXElement] {
        AXSearch.all(AXQuery(role: kAXRadioButtonRole), under: group)
    }

    /// An option's name: its title, else its label.
    static func name(_ element: AXElement) -> String? {
        [element.title, element.label].compactMap(\.self).first { !$0.isEmpty }
    }

    /// Whether an option is the selected one (`AXValue` 1, or `AXSelected`).
    static func isSelected(_ element: AXElement) -> Bool {
        element.valueText == "1" || element.bool(kAXSelectedAttribute) == true
    }
}
