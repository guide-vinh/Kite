import AppKit

extension LayoutChecks {
    /// Interactive elements and static texts that stick out, by more than `LayoutAuditLimits.outsideTolerance`, of
    /// the window's content (`contentRect`, window coordinates) or of their nearest ancestor with a frame. Elements
    /// under a scrolling ancestor are skipped: a scroll view shows part of its content by design. A text field may
    /// reach `LayoutAuditLimits.textFieldOutsetAllowance` further (its alignment-rect insets).
    static func outOfBounds(_ elements: [LayoutElement], contentRect: CGRect) -> [LayoutFinding] {
        let byID = Dictionary(uniqueKeysWithValues: elements.map { ($0.id, $0) })
        return elements.compactMap { element in
            guard !element.frame.isEmpty, !element.isInScrollingAncestor,
                  isInteractive(element) || element.role == staticText
            else {
                return nil
            }
            let allowed = allowedOutset(of: element)
            let outsideWindow = distance(of: element.frame, outside: contentRect)
            if outsideWindow > allowed {
                return outside(element, by: outsideWindow, allowed: allowed, of: "the window's content")
            }
            guard let parent = framedAncestor(of: element, in: byID) else {
                return nil
            }
            let outsideParent = distance(of: element.frame, outside: parent.frame)
            let place = "its parent \(parent.role) \"\(parent.label)\""
            return outsideParent > allowed ? outside(element, by: outsideParent, allowed: allowed, of: place) : nil
        }
    }

    /// How far `element` may reach past its window's content or its parent (points).
    static func allowedOutset(of element: LayoutElement) -> Double {
        let isTextField = element.role == NSAccessibility.Role.textField.rawValue
        return LayoutAuditLimits.outsideTolerance + (isTextField ? LayoutAuditLimits.textFieldOutsetAllowance : 0)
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

    private static func outside(
        _ element: LayoutElement, by distance: Double, allowed: Double, of place: String
    ) -> LayoutFinding {
        LayoutFinding(
            kind: .outside, role: element.role, label: element.label, path: element.path, measured: distance,
            limit: allowed, detail: "is \(format(distance)) pt outside \(place)"
        )
    }
}
