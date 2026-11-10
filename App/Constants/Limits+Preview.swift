import CoreKit

/// Limits of the Markdown preview and the image preview (step 44 items 7 and 8).
extension Limits {
    /// Markdown text larger than this (UTF-8 bytes) is not previewed; the preview shows a notice instead. 512 KiB is
    /// far above any README and keeps the parse (tested at this size, `MarkdownParserPerformanceTests`) and the
    /// layout of the blocks fast.
    static let maxMarkdownPreviewSize = 512 * 1024
    /// Images shown inside the Markdown preview: at most 10 MiB per file and 40 megapixels.
    static let markdownImages = ImageFileLimits(maxFileSize: 10 * 1024 * 1024, maxPixelCount: 40_000_000)
    /// Images opened in the image preview: at most 50 MiB per file and 64 megapixels (about 256 MB decoded). Larger
    /// files show Get Info with the binary notice, as before.
    static let previewImages = ImageFileLimits(maxFileSize: 50 * 1024 * 1024, maxPixelCount: 64_000_000)
    /// The image preview's zoom steps (Zoom In / Zoom Out move to the next one), as scale factors.
    static let imageZoomSteps: [Double] = [0.05, 0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6, 8, 12, 16]
    /// The longest side, in points, the image preview shows an image at (zooming stops there), so a zoomed image never
    /// needs a layer larger than 8192 points.
    static let imagePreviewMaxShownSide: Double = 8192
    /// Above this shown area (square points), the image's transparency backdrop is a plain neutral fill instead of the
    /// checkerboard, whose drawing needs a layer as large as the image (2048 × 2048 points).
    static let imagePreviewCheckerboardMaxArea: Double = 2048 * 2048
}
