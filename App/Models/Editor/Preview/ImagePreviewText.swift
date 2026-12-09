import CoreKit
import Foundation

/// The image preview's texts, from the `Preview` table: the size info ("1,024 × 768 pixels, 48 KB") and the zoom
/// percentage ("150%"), formatted for `locale`.
enum ImagePreviewText {
    /// The Actual Size button's face: the ratio "1:1" (one image pixel per point), the same in every language; its
    /// localized name ("Actual Size") is the help text and VoiceOver label. A symbol read as a third magnifier next
    /// to Zoom In and Zoom Out at toolbar size.
    static let actualSizeMark = "1:1"

    static func info(_ image: DecodedImage, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let width = image.pixelWidth.formatted(.number.locale(locale))
        let height = image.pixelHeight.formatted(.number.locale(locale))
        let size = image.fileSize.formatted(.byteCount(style: .file).locale(locale))
        return String(
            localized: "preview.image.info",
            defaultValue: "\(width) × \(height) pixels, \(size)",
            table: "Preview", bundle: bundle, locale: locale
        )
    }

    static func zoom(_ scale: Double, locale: Locale = .current) -> String {
        scale.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }
}
