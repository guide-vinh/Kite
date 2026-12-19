import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The updater's wiring (DECISIONS N1): the feed configuration read from Info.plist, the real updater created only
/// outside tests with a complete configuration, the hosted (Debug) app without feed, key or updater, and Kite >
/// Check for Updates… right after About Kite, disabled there. Nothing here touches the network.
@MainActor
struct UpdatesWiringTests {
    private nonisolated static let feed = "https://updates.example.test/appcast.xml"
    private nonisolated static let key = "dGVzdC1wdWJsaWMta2V5"
    private nonisolated static let fallback = "https://mirror.example.test/appcast.xml"
    private let logger = LoggerFactory(subsystem: "kite.tests").logger(for: .app)

    private static func info(feed: Any?, key: Any?) -> [String: Any] {
        var info: [String: Any] = [:]
        info[UpdateFeedConfiguration.InfoKey.feedURL] = feed
        info[UpdateFeedConfiguration.InfoKey.publicEDKey] = key
        return info
    }

    @Test func aFeedAndAKeyMakeACompleteConfiguration() {
        let configuration = UpdateFeedConfiguration(infoDictionary: Self.info(feed: Self.feed, key: " \(Self.key)\n"))
        #expect(configuration.feedURL == URL(string: Self.feed))
        #expect(configuration.publicKey == Self.key)
        #expect(configuration.isComplete)
    }

    @Test(arguments: [
        (nil, key), ("", key), ("  ", key), ("http://updates.example.test/appcast.xml", key),
        ("file:///tmp/appcast.xml", key), ("not a url", key), (feed, ""), (feed, " "), (feed, nil),
    ] as [(String?, String?)])
    func aMissingOrUnusableValueIsIncomplete(feed: String?, key: String?) {
        #expect(!UpdateFeedConfiguration(infoDictionary: Self.info(feed: feed, key: key)).isComplete)
    }

    @Test func aLoopbackFeedIsTakenOnlyWhereAllowed() {
        let local = "http://127.0.0.1:49152/appcast.xml"
        let allowed = UpdateFeedConfiguration(
            infoDictionary: Self.info(feed: local, key: Self.key), allowsLoopbackFeed: true
        )
        #expect(allowed.feedURL == URL(string: local))
        #expect(allowed.isComplete)
        #expect(!UpdateFeedConfiguration(infoDictionary: Self.info(feed: local, key: Self.key)).isComplete)
    }

    @Test(arguments: [
        "http://updates.example.test/appcast.xml", "http://localhost/appcast.xml", "http://10.0.0.2/appcast.xml",
        "file:///tmp/appcast.xml", "ftp://127.0.0.1/appcast.xml",
    ])
    func anAllowedLoopbackFeedStillRefusesOtherFeeds(feed: String) {
        let configuration = UpdateFeedConfiguration(
            infoDictionary: Self.info(feed: feed, key: Self.key), allowsLoopbackFeed: true
        )
        #expect(!configuration.isComplete)
    }

    @Test func kiteItselfNeverAllowsALoopbackFeed() {
        #expect(
            !AppEnvironment.allowsLoopbackFeed(bundle: Bundle.main),
            "the test host is Kite, not the live-check copy"
        )
    }

    @Test func aValidFallbackFeedIsReadAndJoinsTheFeeds() throws {
        var info = Self.info(feed: Self.feed, key: Self.key)
        info[UpdateFeedConfiguration.InfoKey.fallbackFeedURL] = " \(Self.fallback)\n"
        let configuration = UpdateFeedConfiguration(infoDictionary: info)
        #expect(configuration.fallbackFeedURL == URL(string: Self.fallback))
        #expect(configuration.isComplete)
        let feeds = try #require(configuration.feeds)
        #expect(feeds.primary == URL(string: Self.feed))
        #expect(feeds.fallback == URL(string: Self.fallback))
    }

    @Test(arguments: [
        nil,
        "",
        " ",
        "http://mirror.example.test/appcast.xml",
        "file:///tmp/appcast.xml",
        "not a url",
        feed,
    ] as [String?])
    func anUnusableOrSameFallbackIsNone(fallback: String?) {
        var info = Self.info(feed: Self.feed, key: Self.key)
        info[UpdateFeedConfiguration.InfoKey.fallbackFeedURL] = fallback
        let configuration = UpdateFeedConfiguration(infoDictionary: info)
        #expect(configuration.fallbackFeedURL == nil)
        #expect(configuration.isComplete, "the fallback is never required")
        #expect(configuration.feeds?.fallback == nil)
    }

    @Test func noFeedMeansNoFeedsEvenWithAFallback() {
        var info = Self.info(feed: nil, key: Self.key)
        info[UpdateFeedConfiguration.InfoKey.fallbackFeedURL] = Self.fallback
        #expect(UpdateFeedConfiguration(infoDictionary: info).feeds == nil)
    }

    @Test func aNonStringValueIsEmpty() {
        let configuration = UpdateFeedConfiguration(infoDictionary: Self.info(feed: 42, key: true))
        #expect(configuration == UpdateFeedConfiguration(feedURL: nil, publicKey: ""))
    }

    @Test func theRealUpdaterIsMadeOnlyOutsideTestsWithACompleteConfiguration() {
        let complete = UpdateFeedConfiguration(feedURL: URL(string: Self.feed), publicKey: Self.key)
        let noKey = UpdateFeedConfiguration(feedURL: URL(string: Self.feed), publicKey: "")
        let noFeed = UpdateFeedConfiguration(feedURL: nil, publicKey: Self.key)
        var made: [Bool] = []
        let fake = FakeUpdateChecker()
        func checker(_ configuration: UpdateFeedConfiguration, underTest: Bool) -> (any UpdateChecking)? {
            AppEnvironment.updateChecker(
                configuration: configuration, isUnderTest: underTest, automaticallyChecks: false, logger: logger
            ) { automatic in
                made.append(automatic)
                return fake
            }
        }
        #expect(checker(noKey, underTest: false) == nil)
        #expect(checker(noFeed, underTest: false) == nil)
        #expect(checker(complete, underTest: true) == nil)
        #expect(made.isEmpty)
        #expect(checker(complete, underTest: false) === fake)
        #expect(made == [false], "made once, with the stored setting")
    }

    /// The hosted test app is the Debug build: its Info.plist has the Sparkle keys, both empty, so no updater runs.
    @Test func theDebugBuildHasNoFeedNoKeyAndNoUpdater() throws {
        let info = try #require(Bundle.main.infoDictionary)
        #expect(info[UpdateFeedConfiguration.InfoKey.feedURL] as? String == "")
        #expect(info[UpdateFeedConfiguration.InfoKey.publicEDKey] as? String == "")
        #expect(info[UpdateFeedConfiguration.InfoKey.fallbackFeedURL] as? String == "")
        #expect(info["SUEnableAutomaticChecks"] as? Bool == false)
        #expect(info["SUVerifyUpdateBeforeExtraction"] as? Bool == true, "the archive is verified before extraction")
        #expect(info["SURequireSignedFeed"] == nil, "not while the unsigned fallback feed is configured (ADR)")
        #expect(!UpdateFeedConfiguration(infoDictionary: info).isComplete)
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        #expect(!environment.updates.isAvailable)
        #expect(!environment.updates.canCheckForUpdates)
    }

    @Test func checkForUpdatesFollowsAboutKiteAndIsDisabledWithoutAnUpdater() async throws {
        let title = String(localized: "menu.app.checkForUpdates")
        let matching = try await MainMenuProbe.allItems().filter { $0.title == title }
        try #require(matching.count == 1, "\(title): \(matching.count) items")
        let item = try #require(matching.first)
        let appMenu = try #require(NSApp.mainMenu?.items.first?.submenu)
        #expect(item.menu === appMenu)
        // SwiftUI's app menu starts with About Kite; the item comes right after it, before the first separator.
        let titles = appMenu.items.map(\.title)
        #expect(appMenu.items.first?.isSeparatorItem == false, "\(titles)")
        #expect(appMenu.index(of: item) == 1, "\(titles)")
        #expect(!item.isEnabled)
        #expect(item.keyEquivalent.isEmpty, "no default shortcut")
    }
}
