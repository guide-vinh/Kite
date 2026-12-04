import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Read-only readings for `FullScreenStrip`: an element's frame, an Accessibility hit test at its centre (the window
/// server's answer, so a window in front of it wins) and the copy's other on-screen windows over it. No input.
@MainActor
struct FullScreenStripReader {
    let pid: pid_t

    func read(_ name: String, _ element: AXElement?, in window: AXElement) -> FullScreenStrip {
        let frame = element.flatMap(TerminalAX.frame(of:))
        let hit = element.flatMap { target in frame.map { lands(at: CGPoint(x: $0.midX, y: $0.midY), on: target) } }
        return FullScreenStrip(
            name: name,
            frame: frame,
            window: TerminalAX.frame(of: window),
            hitLandsOnIt: hit ?? false,
            coveringWindows: frame.map(otherWindows(over:)) ?? []
        )
    }

    /// Whether the element at `point` is `target` or lies inside it.
    private func lands(at point: CGPoint, on target: AXElement) -> Bool {
        var found: AXUIElement?
        let app = AXElement.application(pid: pid)
        guard AXUIElementCopyElementAtPosition(app.raw, Float(point.x), Float(point.y), &found) == .success,
              let found
        else { return false }
        var current: AXElement? = AXElement(raw: found)
        for _ in 0 ..< Self.ancestorLimit {
            guard let element = current else { return false }
            if CFEqual(element.raw, target.raw) {
                return true
            }
            current = element.element(kAXParentAttribute)
        }
        return false
    }

    /// Bounds of the copy's on-screen windows, any layer, other than its largest (the project window), that overlap
    /// `frame`: the full-screen title-bar window when AppKit shows the toolbar.
    private func otherWindows(over frame: CGRect) -> [CGRect] {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        let main = WindowLocator.window(pid: pid)?.id
        return info.compactMap { entry -> CGRect? in
            guard (entry[kCGWindowOwnerPID as String] as? Int) == Int(pid),
                  let number = entry[kCGWindowNumber as String] as? Int, number != main.map(Int.init),
                  let boundsInfo = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo)
            else { return nil }
            let overlap = bounds.intersection(frame)
            return overlap.isNull || overlap.width * overlap.height < 1 ? nil : bounds
        }
    }

    /// How many parents the hit test's element may be below the target (a pill's label inside its button).
    private static let ancestorLimit = 12
}
