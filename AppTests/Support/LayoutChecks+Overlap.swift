import CoreGraphics

extension LayoutChecks {
    /// Sibling elements (same parent) drawn over each other: two interactive elements, or two static texts, whose
    /// frames intersect by more than `LayoutAuditLimits.overlapTolerance` in both directions. A frame that holds
    /// another of a different role whole (a button holding its own label) is not an overlap. One finding per pair,
    /// on the first of the two.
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
        if contains, first.role != second.role {
            return nil
        }
        return LayoutFinding(
            kind: .overlap, role: first.role, label: first.label, path: first.path,
            measured: Double(min(shared.width, shared.height)), limit: tolerance,
            detail: "overlaps \(second.role) \"\(second.label)\" by \(format(shared.width))×\(format(shared.height)) pt"
        )
    }
}
