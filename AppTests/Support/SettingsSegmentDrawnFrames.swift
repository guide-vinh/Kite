import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Where `SettingsSegmentedTrack` draws its items, computed from the track's layout rule instead of read from the view.
/// So a test can judge the frames assistive apps get on code that keeps no record of the drawn frames (the SEGAX2
/// control on 0.1.17) and without the fix's own path (`SettingsSegmentFramesKey`, the accessibility view).
///
/// The rule, the same on both codes: an `HStack` with no spacing; each item is its title's width in
/// `Typography.segmentedItem(selected:)` (the selected item is semibold), which SwiftUI rounds up to whole pixels, plus
/// `Layout.segmentedItemPadding` on each side, and fills the track's height inside `Layout.segmentedTrackInset`; the
/// track is `Layout.segmentedTrackHeight` high and as wide as its items plus the inset on each side.
@MainActor
enum SettingsSegmentDrawnFrames {
    /// The AppKit weights of the segmented item's possible `FontToken` weights (`nil` is the system default).
    private static let weights: [Font.Weight: NSFont.Weight] = [
        .regular: .regular, .medium: .medium, .semibold: .semibold, .bold: .bold,
    ]

    /// Each item's frame, in the coordinates of `area`, for a track centred in `area` (as a harness that gives the
    /// control `.frame(maxWidth: .infinity, maxHeight: .infinity)` places it), at `scale`, on a display of
    /// `backingScale` pixels per point.
    static func frames(
        titles: [String], selected: Int, centredIn area: CGRect, scale: UIScale, backingScale: CGFloat
    ) throws -> [CGRect] {
        let inset = scale.length(Layout.segmentedTrackInset)
        let padding = scale.length(Layout.segmentedItemPadding)
        let height = scale.length(Layout.segmentedTrackHeight)
        let widths = try titles.indices.map { index in
            let token = Typography.segmentedItem(selected: index == selected)
            return try textWidth(titles[index], token: token, scale: scale, backingScale: backingScale) + 2 * padding
        }
        let trackWidth = widths.reduce(0, +) + 2 * inset
        let minY = area.midY - height / 2 + inset
        var minX = area.midX - trackWidth / 2 + inset
        return widths.map { width in
            defer { minX += width }
            return CGRect(x: minX, y: minY, width: width, height: height - 2 * inset)
        }
    }

    /// The width of `text` set in the system font of `token` at `scale`, rounded up to whole pixels.
    private static func textWidth(
        _ text: String, token: FontToken, scale: UIScale, backingScale: CGFloat
    ) throws -> CGFloat {
        let weight = try #require(weights[token.weight ?? .regular], "a weight this model does not map: \(token)")
        let font = NSFont.systemFont(ofSize: scale.resolvedSize(token), weight: weight)
        let width = (text as NSString).size(withAttributes: [.font: font]).width
        return (width * backingScale).rounded(.up) / backingScale
    }
}
