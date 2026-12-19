import AppKit

/// The accessibility stand-in of `SettingsSegmentedControl` (SEGAX): a radio group of
/// `SettingsSegmentAccessibilityElement`s laid over the drawn track. It draws nothing and takes no clicks (the drawn
/// items keep them); each segment's frame is the drawn item's frame, handed in from the track's own layout.
final class SettingsSegmentedAccessibilityView: NSView {
    private var elements: [SettingsSegmentAccessibilityElement] = []

    override var isFlipped: Bool {
        true // SwiftUI's frames are top-left based.
    }

    /// Mirrors `segments` (titles, drawn frames, the chosen index); `select` picks a segment by index.
    func update(
        segments: [SettingsSegmentedAccessibility.Segment],
        chosen: Int?,
        select: @escaping @MainActor (Int) -> Void
    ) {
        let changedChoice = elements.firstIndex(where: \.isChosen) != chosen
        if elements.count != segments.count {
            elements = segments.indices.map { _ in SettingsSegmentAccessibilityElement() }
        }
        for (index, element) in elements.enumerated() {
            element.owner = self
            element.setAccessibilityLabel(segments[index].title)
            element.frameInView = segments[index].frame
            element.isChosen = index == chosen
            element.press = { select(index) }
        }
        if changedChoice, let chosen, elements.indices.contains(chosen) {
            NSAccessibility.post(element: elements[chosen], notification: .valueChanged)
        }
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil // The drawn items under this view take the clicks.
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .radioGroup
    }

    override func accessibilityChildren() -> [Any]? {
        elements
    }
}
