import Foundation

/// The update feed and its signing key, as the build wrote them into Info.plist (`SUFeedURL`, `SUPublicEDKey`, from
/// the `KITE_SPARKLE_FEED_URL` / `KITE_SPARKLE_PUBLIC_KEY` build settings in `project.yml`). Debug leaves both empty;
/// Release has the feed, and the key once the user pasted it. Only a complete configuration starts the real updater.
/// The optional fallback feed (`KITEFallbackFeedURL`, from `KITE_SPARKLE_FALLBACK_FEED_URL`) is loaded when the feed
/// fails to load (ADR 2026-12-03 update-feed-fallback); it follows the feed's rules and is never required.
/// An `http` feed on the loopback address is taken only when the caller allows it (`allowsLoopbackFeed`): the
/// live-check copy of a Debug build, so a real Sparkle install can be checked from a feed the harness serves on this Mac
/// (ADR 2026-12-05 local-feed-for-the-copy; Sparkle itself refuses `file` URLs).
struct UpdateFeedConfiguration: Equatable, Sendable {
    /// Sparkle's Info.plist keys (Sparkle reads the same keys itself when it starts).
    enum InfoKey {
        static let feedURL = "SUFeedURL"
        static let publicEDKey = "SUPublicEDKey"
        /// Kite's own key: Sparkle never reads it; `UpdateFeedFallbackDelegate` hands it to Sparkle when needed.
        static let fallbackFeedURL = "KITEFallbackFeedURL"
    }

    /// The scheme the feed must use.
    static let feedScheme = "https"
    /// The scheme and host of a loopback feed where `allowsLoopbackFeed` lets it (the live-check copy, Debug only).
    static let loopbackFeedScheme = "http"
    static let loopbackHost = "127.0.0.1"

    /// The feed, when it is a valid `https` URL.
    let feedURL: URL?
    /// The EdDSA public key that signs updates (empty when not set).
    let publicKey: String
    /// The feed to load when `feedURL` fails to load: a valid `https` URL other than the feed, or nil.
    let fallbackFeedURL: URL?

    init(feedURL: URL?, publicKey: String, fallbackFeedURL: URL? = nil) {
        self.feedURL = feedURL
        self.publicKey = publicKey
        self.fallbackFeedURL = fallbackFeedURL == feedURL ? nil : fallbackFeedURL
    }

    /// Reads the values from an Info.plist dictionary (`Bundle.infoDictionary`); missing or blank values are empty.
    /// `allowsLoopbackFeed` also takes an `http` URL on `127.0.0.1` as a feed (the live-check copy only, Debug only).
    init(infoDictionary: [String: Any], allowsLoopbackFeed: Bool = false) {
        self.init(
            feedURL: Self.feed(infoDictionary[InfoKey.feedURL], allowsLoopback: allowsLoopbackFeed),
            publicKey: Self.trimmed(infoDictionary[InfoKey.publicEDKey]),
            fallbackFeedURL: Self.feed(infoDictionary[InfoKey.fallbackFeedURL], allowsLoopback: allowsLoopbackFeed)
        )
    }

    /// Both the feed and the key are set: the real updater may start.
    var isComplete: Bool {
        feedURL != nil && !publicKey.isEmpty
    }

    /// A valid `https` feed URL with a host, or nil.
    /// The feeds a check loads, primary first; nil without a feed.
    var feeds: UpdateFeedFallback? {
        feedURL.map { UpdateFeedFallback(primary: $0, fallback: fallbackFeedURL) }
    }

    private static func feed(_ value: Any?, allowsLoopback: Bool) -> URL? {
        guard let url = URL(string: trimmed(value)) else {
            return nil
        }
        switch url.scheme?.lowercased() {
        case feedScheme:
            return url.host() != nil ? url : nil
        case loopbackFeedScheme where allowsLoopback:
            return url.host() == loopbackHost ? url : nil
        default:
            return nil
        }
    }

    private static func trimmed(_ value: Any?) -> String {
        (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
