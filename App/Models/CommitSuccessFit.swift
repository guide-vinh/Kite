import CoreGraphics

/// The one rule of the success text: the lead ("Committed a9f3c1e") stays whole, only the subject truncates, and the
/// subject with its separator drops whole when less than `minimumTail` of it would show. Pure.
struct CommitSuccessFit: Sendable, Equatable {
    /// The lead's whole width.
    let lead: CGFloat
    /// The separator and subject's whole width.
    let tail: CGFloat
    /// The least of the tail worth showing.
    let minimumTail: CGFloat

    /// The tail's width in `available` (`nil`: as much as it wants); 0 drops it.
    func tailWidth(in available: CGFloat?) -> CGFloat {
        guard let available else { return tail }
        let room = available - lead
        return room >= min(tail, minimumTail) ? min(tail, room) : 0
    }
}
