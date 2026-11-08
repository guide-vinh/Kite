import CoreGraphics
@testable import Kite
import Testing

/// The tier rule of brief 30 A (ADR 0036): walking `TypeRamp` upward, a tier landing on or below the tier under it
/// goes one `fontStep` above it, so the ramp is strictly increasing at every text size and no base maps under a
/// smaller base.
struct TextSizeTierTests {
    private static let sizes = UITextSize.allCases

    /// The complete Small ramp of the brief, tier by tier.
    @Test func smallRampCascades() {
        let small = UITextSize.small.scale
        #expect(TypeRamp.tiers.map(small.textSize) == [10, 10.5, 11, 11.5, 12, 12.5, 13, 13.5, 15.5, 27])
    }

    /// Large and Extra Large have no collisions: their ramp is plain rounding, untouched by the rule.
    @Test func largerSizesHaveNoCollisions() {
        #expect(TypeRamp.tiers.map(UITextSize.large.scale.textSize) == [
            12, 12.5, 13, 14, 14.5, 15, 16, 17.5, 19.5, 34.5,
        ])
        #expect(TypeRamp.tiers.map(UITextSize.extraLarge.scale.textSize) == [
            13.5, 14.5, 15, 15.5, 16.5, 17, 18, 19.5, 22, 39,
        ])
        #expect(TypeRamp.tiers.map(UITextSize.medium.scale.textSize) == TypeRamp.tiers)
    }

    @Test(arguments: sizes)
    func rampIsStrictlyIncreasing(size: UITextSize) {
        let resolved = TypeRamp.tiers.map(size.scale.textSize)
        for (lower, higher) in zip(resolved, resolved.dropFirst()) {
            #expect(lower < higher, "\(size): \(resolved)")
        }
    }

    /// Every base from 8 to 40 in 0.5 steps: `textSize` never decreases as the base rises (a table lookup would put
    /// 13.5 under 13 at Small).
    @Test(arguments: sizes)
    func textSizeNeverDecreasesAsTheBaseRises(size: UITextSize) {
        let bases = stride(from: 8 as CGFloat, through: 40, by: 0.5).map(\.self)
        let resolved = bases.map(size.scale.textSize)
        for index in resolved.indices.dropFirst() {
            #expect(resolved[index - 1] <= resolved[index], "\(size): \(bases[index - 1]) \(bases[index])")
        }
    }

    /// The floor stays: nothing scaled below 10, and a base under 10 is not enlarged.
    @Test func theFloorStays() {
        let small = UITextSize.small.scale
        #expect(small.textSize(10.5) == 10)
        #expect(small.textSize(9) == 9)
        #expect(small.textSize(9.5) == 9.5)
    }
}
