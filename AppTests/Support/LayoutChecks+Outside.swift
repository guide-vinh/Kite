import CoreGraphics

extension LayoutChecks {
    /// Interactive elements and static texts that stick out, by more than `LayoutAuditLimits.outsideTolerance`, of
    /// the window's content (`contentRect`, window coordinates) or of their nearest ancestor with a frame. Elements
    /// under a scrolling ancestor are skipped: a scroll view shows part of its content by design.
    static func outOfBounds(_ elements: [LayoutElement], contentRect: CGRect) -> [LayoutFinding] {
        let byID = Dictionary(uniqueKeysWithValues: elements.map { ($0.id, $0) })
        return elements.compactMap { element in
            guard !element.frame.isEmpty, !element.isInScrollingAncestor,
                  isInteractive(element) || element.role == staticText
            else {
                return nil
            }
            let outsideWindow = distance(of: element.frame, outside: contentRect)
            if outsideWindow > LayoutAuditLimits.outsideTolerance {
                return outside(element, by: outsideWindow, of: "the window's content")
            }
            guard let parent = framedAncestor(of: element, in: byID) else {
                return nil
            }
            let outsideParent = distance(of: element.frame, outside: parent.frame)
            return outsideParent > LayoutAuditLimits.outsideTolerance
                ? outside(element, by: outsideParent, of: "its parent \(parent.role) \"\(parent.label)\"")
                : nil
        }
    }

    /// How far `frame` reaches past `bounds` on its worst side (0 when inside).
    static func distance(of frame: CGRect, outside bounds: CGRect) -> Double {
        Double(max(
            bounds.minX - frame.minX, frame.maxX - bounds.maxX, bounds.minY - frame.minY, frame.maxY - bounds.maxY, 0
        ))
    }

    private static func framedAncestor(of element: LayoutElement, in byID: [Int: LayoutElement]) -> LayoutElement? {
        var current = element.parentID.flatMap { byID[$0] }
        while let candidate = current, candidate.frame.isEmpty {
            current = candidate.parentID.flatMap { byID[$0] }
        }
        return current
    }

    private static func outside(_ element: LayoutElement, by distance: Double, of place: String) -> LayoutFinding {
        LayoutFinding(
            kind: .outside, role: element.role, label: element.label, path: element.path, measured: distance,
            limit: LayoutAuditLimits.outsideTolerance, detail: "is \(format(distance)) pt outside \(place)"
        )
    }
}
