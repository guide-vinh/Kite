import RenderDiffCore
import Testing

struct PixelBoxTests {
    private let box = PixelBox(x: 0, y: 0, width: 10, height: 10)

    @Test func sameBoxOverlapsFully() {
        #expect(box.overlapRatio(with: box) == 1)
    }

    @Test func halfShiftedBoxOverlapsByAThird() {
        let shifted = PixelBox(x: 5, y: 0, width: 10, height: 10)
        #expect(box.intersectionArea(with: shifted) == 50)
        #expect(abs(box.overlapRatio(with: shifted) - 50.0 / 150.0) < 1e-9)
    }

    @Test func touchingBoxesDoNotOverlapAndHaveNoGap() {
        let neighbour = PixelBox(x: 10, y: 0, width: 5, height: 5)
        #expect(box.intersectionArea(with: neighbour) == 0)
        #expect(box.gap(to: neighbour) == 0)
    }

    @Test func gapIsTheLargerAxis() {
        let far = PixelBox(x: 14, y: 30, width: 2, height: 2)
        #expect(box.gap(to: far) == 20)
        #expect(far.gap(to: box) == 20)
    }
}
