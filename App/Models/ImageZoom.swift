import CoreGraphics

/// The image preview's zoom (pure): fit to the area (the default), or a fixed scale where one image pixel is one
/// point at 1. Zoom In / Zoom Out move to the next of `Limits.imageZoomSteps` above / below the scale shown now (so
/// zooming from Fit continues from the fitted scale); pinching scales freely within the steps' range. No scale makes
/// the image's longest side larger than `maxShownSide` points, so a huge image is never zoomed into a huge layer
/// (such an image has no Actual Size either).
struct ImageZoom: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        case fit
        case scale(Double)
    }

    /// Relative difference below which two scales count as the same step (floating-point noise).
    static let stepTolerance = 1e-6

    private(set) var mode: Mode = .fit
    let steps: [Double]
    let maxShownSide: Double

    init(steps: [Double] = Limits.imageZoomSteps, maxShownSide: Double = Limits.imagePreviewMaxShownSide) {
        self.steps = steps
        self.maxShownSide = maxShownSide
    }

    /// The scale that shows all of `image` in `area`; never above 1 (a small image is not blown up).
    static func fitScale(image: CGSize, area: CGSize) -> Double {
        guard image.width > 0, image.height > 0, area.width > 0, area.height > 0 else {
            return 1
        }
        return min(1, Double(min(area.width / image.width, area.height / image.height)))
    }

    /// The largest scale for `image`: the last step, or less so its longest side stays within `maxShownSide`.
    func maxScale(image: CGSize) -> Double {
        let longest = Double(max(image.width, image.height))
        let largest = steps.last ?? 1
        return longest > 0 ? min(largest, maxShownSide / longest) : largest
    }

    /// The scale shown for `image` in `area`.
    func scale(image: CGSize, area: CGSize) -> Double {
        switch mode {
        case .fit: Self.fitScale(image: image, area: area)
        case let .scale(scale): scale
        }
    }

    func canZoomIn(image: CGSize, area: CGSize) -> Bool {
        nextStep(above: scale(image: image, area: area), image: image) != nil
    }

    func canZoomOut(image: CGSize, area: CGSize) -> Bool {
        nextStep(below: scale(image: image, area: area)) != nil
    }

    /// Whether Actual Size applies: not shown at 1 already, and 1 is within `maxScale(image:)`.
    func canShowActualSize(image: CGSize) -> Bool {
        mode != .scale(1) && maxScale(image: image) >= 1
    }

    var isFit: Bool {
        mode == .fit
    }

    mutating func zoomIn(image: CGSize, area: CGSize) {
        if let next = nextStep(above: scale(image: image, area: area), image: image) {
            mode = .scale(next)
        }
    }

    mutating func zoomOut(image: CGSize, area: CGSize) {
        if let next = nextStep(below: scale(image: image, area: area)) {
            mode = .scale(next)
        }
    }

    mutating func actualSize(image: CGSize) {
        if canShowActualSize(image: image) {
            mode = .scale(1)
        }
    }

    mutating func fit() {
        mode = .fit
    }

    /// Scales the shown scale by `factor` (a pinch), clamped to the first step and `maxScale(image:)`.
    mutating func magnify(by factor: Double, image: CGSize, area: CGSize) {
        guard let smallest = steps.first, factor > 0 else {
            return
        }
        let upper = max(maxScale(image: image), smallest)
        mode = .scale(min(max(scale(image: image, area: area) * factor, smallest), upper))
    }

    private func nextStep(above scale: Double, image: CGSize) -> Double? {
        let limit = maxScale(image: image) * (1 + Self.stepTolerance)
        return steps.first { $0 > scale * (1 + Self.stepTolerance) && $0 <= limit }
    }

    private func nextStep(below scale: Double) -> Double? {
        steps.last { $0 < scale * (1 - Self.stepTolerance) }
    }
}
