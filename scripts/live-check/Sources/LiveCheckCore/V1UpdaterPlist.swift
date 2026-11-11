import Foundation

/// V1.updater: the copy's Sparkle keys as the build wrote them (`SUFeedURL`, `SUPublicEDKey`; the app's
/// `UpdateFeedConfiguration` reads the same keys). The app starts its updater only with both a feed and a public key;
/// the Release copy is expected to have the feed and an empty (or absent) key, so its updater is inert. Texts report
/// presence only, never the values.
public struct V1UpdaterPlist: Sendable, Equatable {
    public static let feedURLKey = "SUFeedURL"
    public static let publicKeyKey = "SUPublicEDKey"

    public let hasFeedURL: Bool
    public let hasPublicKey: Bool

    public init(feedURL: Any?, publicKey: Any?) {
        hasFeedURL = Self.isPresent(feedURL)
        hasPublicKey = Self.isPresent(publicKey)
    }

    public init(infoDictionary: [String: Any]) {
        self.init(feedURL: infoDictionary[Self.feedURLKey], publicKey: infoDictionary[Self.publicKeyKey])
    }

    /// Feed set, key empty: the app's own rule gives no updater.
    public var isInert: Bool {
        hasFeedURL && !hasPublicKey
    }

    public var summary: String {
        "\(Self.feedURLKey) \(hasFeedURL ? "present" : "absent or empty"), "
            + "\(Self.publicKeyKey) \(hasPublicKey ? "present" : "absent or empty")"
    }

    static func isPresent(_ value: Any?) -> Bool {
        guard let text = value as? String else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
