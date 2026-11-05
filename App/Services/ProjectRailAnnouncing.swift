import Foundation

/// Speaks a short message to VoiceOver users (an accessibility announcement), e.g. "Moved Kite to position 2" after
/// a Move Up / Move Down custom action on a rail tile.
@MainActor
protocol ProjectRailAnnouncing: AnyObject {
    func announce(_ message: String)
}
