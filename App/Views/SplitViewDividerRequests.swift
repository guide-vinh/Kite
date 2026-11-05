import AppKit

/// The divider requests of a `SplitViewDividerPositioner` (its coordinator): the retry of a request that did not fit
/// (`SplitViewWidthRetry`), and a request held while the column is hidden. AppKit's `setPosition(_:ofDividerAt:)`
/// opens a collapsed column, so a request taken while the column is hidden is held, and applied once the column is
/// shown again; hiding the column also stops a pending retry and holds its request (fix round M2-2).
@MainActor
final class SplitViewDividerRequests {
    let retry = SplitViewWidthRetry()
    /// The request the divider was last moved for; held again when the column is hidden while it is still retried.
    var moved: Double?
    /// The request to apply once the column is shown.
    private(set) var held: Double?

    /// The column is hidden: holds `request` (or, when there is none, the request a pending retry is still applying)
    /// and stops the retry, so the divider of the collapsed column is not moved.
    func hold(_ request: Double?) {
        if let request {
            held = request
        } else if retry.isPending, let moved {
            held = moved
        }
        retry.cancel()
    }

    /// The column is shown: the held request, which is no longer held.
    func takeHeld() -> Double? {
        defer { held = nil }
        return held
    }

    /// Drops the retry and the held request (the positioner is dismantled).
    func cancel() {
        retry.cancel()
        held = nil
    }
}
