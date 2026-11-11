import CoreGraphics
@testable import Kite
import Testing

/// `ImageZoom`: fit by default (never above 100 %), zoom steps from the shown scale, actual size, pinch clamping and
/// the shown-size cap.
struct ImageZoomTests {
    private static let photo = CGSize(width: 2000, height: 1000)
    private static let icon = CGSize(width: 64, height: 64)
    private static let area = CGSize(width: 500, height: 500)

    @Test func fitShowsTheWholeImageButNeverEnlargesIt() {
        #expect(ImageZoom.fitScale(image: Self.photo, area: Self.area) == 0.25)
        #expect(ImageZoom.fitScale(image: CGSize(width: 1000, height: 2000), area: Self.area) == 0.25)
        #expect(ImageZoom.fitScale(image: Self.icon, area: Self.area) == 1)
        #expect(ImageZoom.fitScale(image: Self.photo, area: .zero) == 1)
        let zoom = ImageZoom()
        #expect(zoom.isFit)
        #expect(zoom.scale(image: Self.photo, area: Self.area) == 0.25)
    }

    @Test func zoomingContinuesFromTheFittedScale() {
        var zoom = ImageZoom()
        let area = CGSize(width: 600, height: 600) // Fits the photo at 0.3.
        zoom.zoomIn(image: Self.photo, area: area)
        #expect(zoom.mode == .scale(0.5))
        zoom = ImageZoom()
        zoom.zoomOut(image: Self.photo, area: area)
        #expect(zoom.mode == .scale(0.25))
    }

    @Test func stepsMoveOneAtATimeAndStopAtTheEnds() {
        var zoom = ImageZoom(steps: [0.5, 1, 2], maxShownSide: 100_000)
        zoom.actualSize(image: Self.icon)
        zoom.zoomIn(image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(2))
        #expect(!zoom.canZoomIn(image: Self.icon, area: Self.area))
        zoom.zoomIn(image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(2))
        zoom.zoomOut(image: Self.icon, area: Self.area)
        zoom.zoomOut(image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(0.5))
        #expect(!zoom.canZoomOut(image: Self.icon, area: Self.area))
    }

    @Test func actualSizeAndFit() {
        var zoom = ImageZoom()
        #expect(zoom.canShowActualSize(image: Self.photo))
        zoom.actualSize(image: Self.photo)
        #expect(zoom.mode == .scale(1))
        #expect(!zoom.canShowActualSize(image: Self.photo))
        zoom.fit()
        #expect(zoom.isFit)
    }

    @Test func noScaleShowsTheImageBeyondTheMaximumSide() {
        var zoom = ImageZoom(steps: [0.5, 1, 2, 4], maxShownSide: 4000)
        #expect(zoom.maxScale(image: Self.photo) == 2)
        zoom.actualSize(image: Self.photo)
        zoom.zoomIn(image: Self.photo, area: Self.area)
        #expect(zoom.mode == .scale(2))
        #expect(!zoom.canZoomIn(image: Self.photo, area: Self.area))
        let huge = CGSize(width: 8000, height: 10)
        #expect(!ImageZoom(steps: [0.5, 1, 2], maxShownSide: 4000).canShowActualSize(image: huge))
    }

    @Test func pinchingIsClampedToTheStepsRange() {
        var zoom = ImageZoom(steps: [0.25, 1, 8], maxShownSide: 100_000)
        zoom.actualSize(image: Self.icon)
        zoom.magnify(by: 1.5, image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(1.5))
        zoom.magnify(by: 100, image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(8))
        zoom.magnify(by: 0.0001, image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(0.25))
        zoom.magnify(by: 0, image: Self.icon, area: Self.area)
        #expect(zoom.mode == .scale(0.25))
    }
}
