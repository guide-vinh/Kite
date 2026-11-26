import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Read-only Accessibility helpers of the terminal, window and project checks: frames, texts under an element,
/// windows by content, and a window's own buttons. No input here (that goes through `InputGate`).
@MainActor
enum TerminalAX {
    /// An element's frame in global top-left screen coordinates, from `AXPosition` and `AXSize`.
    static func frame(of element: AXElement) -> CGRect? {
        guard let position = element.attribute(kAXPositionAttribute), let size = element.attribute(kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
              AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &extent)
        else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    /// Every text under `root` (titles, labels, values), for "does the copy show X" questions.
    static func texts(under root: AXElement) -> [String] {
        AXSearch.all(AXQuery(), under: root).flatMap { element in
            [element.title, element.label, element.valueText].compactMap(\.self).filter { !$0.isEmpty }
        }
    }

    /// The combined texts of one element (a SwiftUI pill combines its children into one label).
    static func ownTexts(_ element: AXElement) -> [String?] {
        [element.title, element.label, element.valueText, element.help]
    }

    /// The first window of the copy that has an element matching `query`.
    static func window(containing query: AXQuery, in app: AXElement) -> AXElement? {
        app.windows.first { AXSearch.first(query, under: $0) != nil }
    }

    /// The first element matching `query` in any window of the copy (sheets are children of their window).
    static func anywhere(_ query: AXQuery, in app: AXElement) -> AXElement? {
        for window in app.windows {
            if let found = AXSearch.first(query, under: window) {
                return found
            }
        }
        return nil
    }

    /// A window's close button (`AXCloseButton`), or `nil`.
    static func closeButton(of window: AXElement) -> AXElement? {
        window.element(kAXCloseButtonAttribute)
    }

    /// Whether a window is in full screen (`AXFullScreen`).
    static func isFullScreen(_ window: AXElement) -> Bool {
        window.bool("AXFullScreen") == true
    }

    /// The button labelled `label` (or titled so) under `root`.
    static func button(_ label: String, under root: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(role: kAXButtonRole, label: label), under: root)
            ?? AXSearch.first(AXQuery(role: kAXButtonRole, title: label), under: root)
    }

    /// A short description of a frame, or "no frame".
    static func describe(_ element: AXElement?) -> String {
        element.flatMap(frame(of:)).map(TerminalGeometry.describe) ?? "no frame"
    }
}
