import Foundation

/// The update feed and its signing key, as the build wrote them into Info.plist (`SUFeedURL`, `SUPublicEDKey`, from
/// the `KITE_SPARKLE_FEED_URL` / `KITE_SPARKLE_PUBLIC_KEY` build settings in `project.yml`). Debug leaves both empty;
/// Release has the feed, and the key once the user pasted it. Only a complete configuration starts the real updater.
struct UpdateFeedConfiguration: Equatable, Sendable {
    /// Sparkle's Info.plist keys (Sparkle reads the same keys itself when it starts).
    enum InfoKey {
        static let feedURL = "SUFeedURL"
        static let publicEDKey = "SUPublicEDKey"
    }

    /// The only scheme the feed may use.
    static let feedScheme = "https"

    /// The feed, when it is a valid `https` URL.
    let feedURL: URL?
    /// The EdDSA public key that signs updates (empty when not set).
    let publicKey: String

    init(feedURL: URL?, publicKey: String) {
        self.feedURL = feedURL
        self.publicKey = publicKey
    }

    /// Reads both values from an Info.plist dictionary (`Bundle.infoDictionary`); missing or blank values are empty.
    init(infoDictionary: [String: Any]) {
        let feed = Self.trimmed(infoDictionary[InfoKey.feedURL])
        let url = URL(string: feed)
        feedURL = url?.scheme?.lowercased() == Self.feedScheme && url?.host() != nil ? url : nil
        publicKey = Self.trimmed(infoDictionary[InfoKey.publicEDKey])
    }

    /// Both the feed and the key are set: the real updater may start.
    var isComplete: Bool {
        feedURL != nil && !publicKey.isEmpty
    }

    private static func trimmed(_ value: Any?) -> String {
        (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
