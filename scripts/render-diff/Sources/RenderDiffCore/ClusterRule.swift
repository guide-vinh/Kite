/// When two changed images belong to one cluster (see the rule at the top of `render-diff/main.swift`).
public struct ClusterRule: Sendable, Equatable {
    /// Images of any family join when their boxes overlap by at least this intersection-over-union.
    public static let standardMinimumOverlap = 0.5
    /// Images of the same family join when their boxes are at most this fraction of the image's longer side apart.
    public static let standardFamilyGapFraction = 0.03
    public static let standard = ClusterRule(
        minimumOverlap: standardMinimumOverlap,
        familyGapFraction: standardFamilyGapFraction
    )

    public let minimumOverlap: Double
    public let familyGapFraction: Double

    public init(minimumOverlap: Double, familyGapFraction: Double) {
        self.minimumOverlap = minimumOverlap
        self.familyGapFraction = familyGapFraction
    }

    public func joins(_ first: ImageDifference, _ second: ImageDifference) -> Bool {
        guard first.size == second.size else { return false }
        if first.box.overlapRatio(with: second.box) >= minimumOverlap {
            return true
        }
        let longerSide = Double(max(first.size.width, first.size.height))
        return first.family == second.family && Double(first.box.gap(to: second.box)) <= familyGapFraction * longerSide
    }
}
