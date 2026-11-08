@testable import Kite
import SwiftUI
import Testing

/// The card's appear scale (`PopupCardScaleEffect`) draws what a plain scale about the centre draws, and is not affine.
struct PopupCardScaleEffectTests {
    /// The widest card, and a margin: at Extra Large the card is narrower than this.
    private static let size = CGSize(width: 1200, height: 900)
    /// How far a point may land from where the plain scale puts it: far below a pixel.
    private static let tolerance: CGFloat = 0.002
    private static let start = Motion.popupStartScale(reduceMotion: false)

    private func position(of point: CGPoint, under transform: ProjectionTransform) -> CGPoint {
        let weight = point.x * transform.m13 + point.y * transform.m23 + transform.m33
        return CGPoint(
            x: (point.x * transform.m11 + point.y * transform.m21 + transform.m31) / weight,
            y: (point.x * transform.m12 + point.y * transform.m22 + transform.m32) / weight
        )
    }

    @Test(arguments: [0.0, 0.25, 0.5, 0.75, 0.99])
    func aPointLandsWhereAPlainScaleWouldPutIt(progress: CGFloat) {
        let scale = Self.start + (1 - Self.start) * progress
        let transform = PopupCardScaleEffect(scale: scale).effectValue(size: Self.size)
        #expect(!transform.isAffine)
        let centre = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2)
        for corner in [
            CGPoint.zero,
            CGPoint(x: Self.size.width, y: 0),
            CGPoint(x: Self.size.width, y: Self.size.height),
        ] {
            let moved = position(of: corner, under: transform)
            #expect(abs(moved.x - (centre.x + (corner.x - centre.x) * scale)) <= Self.tolerance)
            #expect(abs(moved.y - (centre.y + (corner.y - centre.y) * scale)) <= Self.tolerance)
        }
    }

    @Test func atRestTheCardHasNoTransform() {
        #expect(PopupCardScaleEffect(scale: 1).effectValue(size: Self.size).isIdentity)
    }
}
