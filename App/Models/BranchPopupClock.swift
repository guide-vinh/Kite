import Foundation

/// What a branch popup's relative dates read (git spec §2): the moment "now" and the calendar that counts its days.
struct BranchPopupClock: Sendable {
    var now: @Sendable () -> Date
    var calendar: Calendar

    /// The real clock and the user's calendar.
    static var system: Self {
        Self(now: { Date() }, calendar: .current)
    }
}
