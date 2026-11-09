import Foundation

/// Speaks a short message to VoiceOver users (an accessibility announcement), e.g. "Moved Kite to position 2" after
/// a Move Up / Move Down custom action on a rail tile, or a commit's success (the toast is not spoken by itself).
@MainActor
protocol ProjectRailAnnouncing: AnyObject, Sendable {
    func announce(_ message: String)
}
