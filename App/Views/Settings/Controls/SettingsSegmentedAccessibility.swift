import SwiftUI

/// Hands the drawn segments of `SettingsSegmentedTrack` to `SettingsSegmentedAccessibilityView` (SEGAX): laid over the
/// track, at the track's size, with each segment's frame read from the drawn item's own bounds
/// (`SettingsSegmentFramesKey`), so drawing and accessibility share one layout.
struct SettingsSegmentedAccessibility: NSViewRepresentable {
    /// One drawn segment: its option's title and its frame in the track.
    struct Segment: Equatable {
        let title: String
        let frame: CGRect
    }

    let segments: [Segment]
    let chosen: Int?
    let select: @MainActor (Int) -> Void

    func makeNSView(context _: Context) -> SettingsSegmentedAccessibilityView {
        SettingsSegmentedAccessibilityView()
    }

    func updateNSView(_ view: SettingsSegmentedAccessibilityView, context _: Context) {
        view.update(segments: segments, chosen: chosen, select: select)
    }
}
