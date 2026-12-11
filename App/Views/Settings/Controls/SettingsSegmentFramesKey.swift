import SwiftUI

/// The bounds of each drawn item of `SettingsSegmentedTrack`, by option index: the one layout that both the drawing
/// and the accessibility segments (`SettingsSegmentedAccessibility`) use (SEGAX).
struct SettingsSegmentFramesKey: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, next in next }
    }
}
