import CoreGraphics
import CoreKit
import Foundation
import Observation

/// The image open in an editor tab (FR-EDIT-38): the decoded image and its zoom. Read-only: it has no buffer, so the
/// tab is never dirty and Save stays disabled. The view reports the area it draws in with each zoom action, so the
/// fitted scale is the one shown.
@MainActor
@Observable
final class ImagePreviewViewModel {
    /// The tab's file; follows renames (`EditorViewModel+FileMoves`).
    var url: URL
    let image: DecodedImage
    private(set) var zoom = ImageZoom()

    init(url: URL, image: DecodedImage) {
        self.url = url
        self.image = image
    }

    /// The image's size in points (one pixel per point at 100 %).
    var imageSize: CGSize {
        CGSize(width: image.pixelWidth, height: image.pixelHeight)
    }

    func scale(in area: CGSize) -> Double {
        zoom.scale(image: imageSize, area: area)
    }

    func canZoomIn(in area: CGSize) -> Bool {
        zoom.canZoomIn(image: imageSize, area: area)
    }

    func canZoomOut(in area: CGSize) -> Bool {
        zoom.canZoomOut(image: imageSize, area: area)
    }

    func zoomIn(in area: CGSize) {
        zoom.zoomIn(image: imageSize, area: area)
    }

    func zoomOut(in area: CGSize) {
        zoom.zoomOut(image: imageSize, area: area)
    }

    var canShowActualSize: Bool {
        zoom.canShowActualSize(image: imageSize)
    }

    func actualSize() {
        zoom.actualSize(image: imageSize)
    }

    func fit() {
        zoom.fit()
    }

    func magnify(by factor: Double, in area: CGSize) {
        zoom.magnify(by: factor, image: imageSize, area: area)
    }
}
