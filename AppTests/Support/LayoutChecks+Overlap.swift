import CoreGraphics

extension LayoutChecks {
    /// Sibling elements (same parent) drawn over each other: two interactive elements, or two static texts, whose
    /// frames intersect by more than `LayoutAuditLimits.overlapTolerance` in both directions. A frame that holds
    /// another of a different role whole (a button holding its own label) is not an overlap, nor is a control wholly
    /// inside a sibling control `LayoutAuditLimits.nestedControlAreaRatio` times its area (`isNested`), nor a
    /// SwiftUI button and its own AppKit button (`isBackingView`). One finding per pair, on the first of the two.
    static func overlaps(_ elements: [LayoutElement]) -> [LayoutFinding] {
        let candidates = elements.filter { !$0.frame.isEmpty && (isInteractive($0) || $0.role == staticText) }
        let siblings = Dictionary(grouping: candidates) { $0.parentID }
        return siblings.keys
            .sorted { ($0 ?? -1) < ($1 ?? -1) }
            .flatMap { siblings[$0].map(overlaps(among:)) ?? [] }
    }

    private static func overlaps(among siblings: [LayoutElement]) -> [LayoutFinding] {
        var findings: [LayoutFinding] = []
        for (index, first) in siblings.enumerated() {
            for second in siblings[(index + 1)...] {
                if let finding = overlap(first, second) {
                    findings.append(finding)
                }
            }
        }
        return findings
    }

    private static func overlap(_ first: LayoutElement, _ second: LayoutElement) -> LayoutFinding? {
        let sameKind = isInteractive(first) == isInteractive(second)
        guard sameKind else {
            return nil
        }
        let shared = first.frame.intersection(second.frame)
        let tolerance = LayoutAuditLimits.overlapTolerance
        guard !shared.isNull, shared.width > tolerance, shared.height > tolerance else {
            return nil
        }
        let contains = first.frame.contains(second.frame) || second.frame.contains(first.frame)
        if contains, first.role != second.role || isNested(first, second) || isBackingView(first, second) {
            return nil
        }
        return LayoutFinding(
            kind: .overlap, role: first.role, label: first.label, path: first.path,
            measured: Double(min(shared.width, shared.height)), limit: tolerance,
            detail: "overlaps \(second.role) \"\(second.label)\" by \(format(shared.width))×\(format(shared.height)) pt"
        )
    }

    /// Two interactive elements, one wholly inside the other and at most `1 / nestedControlAreaRatio` of its area: a
    /// control nested in a larger one (a tab pill's close button, which the accessibility tree lists as the pill's
    /// sibling), drawn on it by design.
    static func isNested(_ first: LayoutElement, _ second: LayoutElement) -> Bool {
        guard isInteractive(first), isInteractive(second) else {
            return false
        }
        let (inner, outer) = area(of: first.frame) <= area(of: second.frame) ? (first, second) : (second, first)
        return outer.frame.contains(inner.frame)
            && area(of: outer.frame) >= LayoutAuditLimits.nestedControlAreaRatio * area(of: inner.frame)
    }

    /// One control seen twice: SwiftUI lists a button's accessibility node and the unlabelled AppKit button that
    /// draws it (`SwiftUIAppKitButton`) as siblings, one holding the other (`f12-minimum-banner-*`: "Retry" 30.5×16.5
    /// and an AppKit button of the same frame; "Dismiss" 9.5×9.5 inside a 12.5×11.5 AppKit button). The caller has
    /// checked that one frame holds the other.
    static func isBackingView(_ first: LayoutElement, _ second: LayoutElement) -> Bool {
        guard first.role == second.role, first.source != second.source else {
            return false
        }
        return (first.source == .appKit ? first : second).label.isEmpty
    }

    private static func area(of rect: CGRect) -> Double {
        Double(rect.width * rect.height)
    }
}
