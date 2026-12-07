import CoreGraphics
@testable import LiveCheckCore
import Testing

/// The focus ring check sees a whole ring, and the sides a cut one misses.
struct FocusRingSidesTests {
    private static let panel = CGRect(x: 20, y: 10, width: 360, height: 100)
    private static let item = CGRect(x: 20, y: 40, width: 360, height: 28)

    /// A dark panel on a blue desktop, with a 2 px ring on `ring`'s edge, drawn only inside the panel.
    private func sides(ring: CGRect?) throws -> Set<FocusRingSides.Side> {
        var bytes: [UInt8] = []
        for y in 0 ..< 120 {
            for x in 0 ..< 400 {
                let point = CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5)
                let isRing = ring.map { $0.contains(point) && !$0.insetBy(dx: 2, dy: 2).contains(point) } ?? false
                if !Self.panel.contains(point) {
                    bytes += [20, 60, 120, 255]
                } else {
                    bytes += isRing ? [75, 168, 245, 255] : [25, 32, 44, 255]
                }
            }
        }
        let image = try #require(RGBAImage(width: 400, height: 120, bytesPerRow: 1600, bytes: bytes))
        return FocusRingSides.shown(in: image, item: Self.item, container: Self.panel, scale: 1)
    }

    @Test func aRingInsideTheItemIsWhole() throws {
        #expect(try sides(ring: Self.item.insetBy(dx: 8, dy: 0)) == Set(FocusRingSides.Side.allCases))
    }

    @Test func aRingAroundTheItemLosesThePanelsSides() throws {
        #expect(try sides(ring: Self.item.insetBy(dx: -3, dy: -3)) == [.top, .bottom])
    }

    @Test func noRingOrAnotherItemsRingIsNone() throws {
        #expect(try sides(ring: nil).isEmpty)
        #expect(try sides(ring: Self.item.insetBy(dx: 8, dy: 0).offsetBy(dx: 0, dy: 28)).isSubset(of: [.bottom]))
    }
}
