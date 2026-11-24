import Foundation

/// V1.updater: the copy's Sparkle keys (brief LC2-p5 item 3). The app starts its updater only with both a feed and a
/// public key (`UpdateFeedConfiguration`), so "updater present" is `SUFeedURL` and `SUPublicEDKey` both set; the
/// harness turned automatic checks and updates off in the copy (`CopyUpdaterSettings`), read back by
/// `UpdaterOffReading`. Texts report presence only, never the feed or the key.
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

    /// Feed and key set: the copy has its updater.
    public var hasUpdater: Bool {
        hasFeedURL && hasPublicKey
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
