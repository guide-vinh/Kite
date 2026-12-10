import Foundation

/// Which update feed Sparkle loads, and whether a check retries with the other one (ADR 2026-12-03
/// update-feed-fallback). Pure state, driven by `UpdateFeedFallbackDelegate` from Sparkle's callbacks:
/// - a check loads `feedURL`: the primary feed, or the fallback once the fallback was the one that loaded;
/// - when that feed fails to load (no appcast loaded in the check), the same check runs once more with the other
///   feed, and the error of the first attempt stays hidden; when the retry fails too, its error shows and the next
///   check starts with the primary again;
/// - the choice lives for this session only (nothing is persisted).
struct UpdateFeedFallback: Equatable, Sendable {
    enum Feed: Equatable, Sendable {
        case primary
        case fallback
    }

    let primary: URL
    let fallback: URL?
    /// The feed the current (or next) attempt loads.
    private(set) var current: Feed = .primary
    /// The current attempt is the retry of a check whose first feed failed to load.
    private(set) var isRetry = false
    private var appcastLoaded = false
    private var failureHandled = false
    private var retryPending = false

    init(primary: URL, fallback: URL?) {
        self.primary = primary
        self.fallback = fallback
    }

    /// The URL of the feed the current attempt loads.
    var feedURL: URL {
        current == .fallback ? fallback ?? primary : primary
    }

    /// Sparkle loaded an appcast in this attempt: errors after it are not feed failures.
    mutating func appcastDidLoad() {
        appcastLoaded = true
    }

    /// Sparkle is about to show `failure` to the user. True when it must stay hidden because the check runs again
    /// with the other feed.
    mutating func shouldHideError(_ failure: UpdateCheckFailure?) -> Bool {
        guard isFeedLoad(failure), !failureHandled else { return false }
        decideRetry()
        return retryPending
    }

    /// The attempt ended with `failure` (nil: success or no update). True when the same check must start again now,
    /// with `feedURL` already switched to the other feed.
    mutating func cycleDidFinish(_ failure: UpdateCheckFailure?) -> Bool {
        if isFeedLoad(failure), !failureHandled {
            decideRetry()
        }
        let retry = retryPending
        if !retry {
            isRetry = false
        }
        appcastLoaded = false
        failureHandled = false
        retryPending = false
        return retry
    }

    private func isFeedLoad(_ failure: UpdateCheckFailure?) -> Bool {
        failure == .feedLoad && !appcastLoaded
    }

    private mutating func decideRetry() {
        failureHandled = true
        guard !isRetry, fallback != nil else {
            // Both feeds failed in this check (or there is no fallback): the next check starts with the primary.
            current = .primary
            isRetry = false
            retryPending = false
            return
        }
        current = current == .primary ? .fallback : .primary
        isRetry = true
        retryPending = true
    }
}
