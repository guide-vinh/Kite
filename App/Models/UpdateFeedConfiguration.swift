import Foundation

/// The update feed and its signing key, as the build wrote them into Info.plist (`SUFeedURL`, `SUPublicEDKey`, from
/// the `KITE_SPARKLE_FEED_URL` / `KITE_SPARKLE_PUBLIC_KEY` build settings in `project.yml`). Debug leaves both empty;
/// Release has the feed, and the key once the user pasted it. Only a complete configuration starts the real updater.
/// The optional fallback feed (`KITEFallbackFeedURL`, from `KITE_SPARKLE_FALLBACK_FEED_URL`) is loaded when the feed
/// fails to load (ADR 2026-12-03 update-feed-fallback); it follows the feed's rules and is never required.
struct UpdateFeedConfiguration: Equatable, Sendable {
    /// Sparkle's Info.plist keys (Sparkle reads the same keys itself when it starts).
    enum InfoKey {
        static let feedURL = "SUFeedURL"
        static let publicEDKey = "SUPublicEDKey"
        /// Kite's own key: Sparkle never reads it; `UpdateFeedFallbackDelegate` hands it to Sparkle when needed.
        static let fallbackFeedURL = "KITEFallbackFeedURL"
    }

    /// The only scheme the feed may use.
    static let feedScheme = "https"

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
    init(infoDictionary: [String: Any]) {
        self.init(
            feedURL: Self.feed(infoDictionary[InfoKey.feedURL]),
            publicKey: Self.trimmed(infoDictionary[InfoKey.publicEDKey]),
            fallbackFeedURL: Self.feed(infoDictionary[InfoKey.fallbackFeedURL])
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

    private static func feed(_ value: Any?) -> URL? {
        let url = URL(string: trimmed(value))
        return url?.scheme?.lowercased() == feedScheme && url?.host() != nil ? url : nil
    }

    private static func trimmed(_ value: Any?) -> String {
        (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
