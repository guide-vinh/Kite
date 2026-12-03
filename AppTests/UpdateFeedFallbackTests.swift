import Foundation
@testable import Kite
import Testing

/// The feed fallback's decisions (ADR 2026-12-03 update-feed-fallback): which feed a check loads, when the same check
/// runs again with the other feed, when Sparkle's error stays hidden, and Sparkle's errors read as feed failures.
/// Pure state: no Sparkle, no network.
struct UpdateFeedFallbackTests {
    private static let primary = URL(string: "https://updates.example.test/appcast.xml")
    private static let backup = URL(string: "https://mirror.example.test/appcast.xml")

    private static func fallback(withBackup: Bool = true) throws -> UpdateFeedFallback {
        let other = try #require(backup)
        return try UpdateFeedFallback(primary: #require(primary), fallback: withBackup ? other : nil)
    }

    private static func sparkleError(_ code: Int) -> NSError {
        NSError(domain: UpdateCheckFailure.SparkleCode.domain, code: code)
    }

    @Test func aCheckStartsWithThePrimaryFeed() throws {
        let state = try Self.fallback()
        #expect(state.current == .primary)
        #expect(state.feedURL == Self.primary)
    }

    /// A user-initiated check: Sparkle asks before its alert, then ends the cycle; the retry loads the fallback.
    @Test func aUserCheckHidesThePrimaryFailureAndRetriesWithTheFallback() throws {
        var state = try Self.fallback()
        let hidden1 = state.shouldHideError(.feedLoad)
        #expect(hidden1)
        let retries2 = state.cycleDidFinish(.feedLoad)
        #expect(retries2, "the same check runs again")
        #expect(state.feedURL == Self.backup)
        #expect(state.isRetry)
        state.appcastDidLoad()
        let retries3 = state.cycleDidFinish(nil)
        #expect(!retries3)
        #expect(!state.isRetry)
        #expect(state.feedURL == Self.backup, "the fallback stays for the session")
    }

    /// A background check shows no alert: the decision comes from the end of the cycle alone.
    @Test func aBackgroundCheckRetriesFromTheEndOfTheCycle() throws {
        var state = try Self.fallback()
        let retries4 = state.cycleDidFinish(.feedLoad)
        #expect(retries4)
        #expect(state.feedURL == Self.backup)
        let retries5 = state.cycleDidFinish(nil)
        #expect(!retries5)
        #expect(state.feedURL == Self.backup)
    }

    @Test func whenBothFeedsFailTheSecondErrorShowsAndTheNextCheckStartsWithThePrimary() throws {
        var state = try Self.fallback()
        let hidden6 = state.shouldHideError(.feedLoad)
        #expect(hidden6)
        let retries7 = state.cycleDidFinish(.feedLoad)
        #expect(retries7)
        let hidden8 = state.shouldHideError(.feedLoad)
        #expect(!hidden8, "the retry's error is shown")
        let retries9 = state.cycleDidFinish(.feedLoad)
        #expect(!retries9, "no third attempt")
        #expect(state.feedURL == Self.primary)
        #expect(!state.isRetry)
    }

    @Test func aRememberedFallbackThatFailsRetriesWithThePrimary() throws {
        var state = try Self.fallback()
        let retries10 = state.cycleDidFinish(.feedLoad)
        #expect(retries10)
        let retries11 = state.cycleDidFinish(nil)
        #expect(!retries11)
        #expect(state.feedURL == Self.backup)
        let hidden12 = state.shouldHideError(.feedLoad)
        #expect(hidden12)
        let retries13 = state.cycleDidFinish(.feedLoad)
        #expect(retries13)
        #expect(state.feedURL == Self.primary)
        let retries14 = state.cycleDidFinish(nil)
        #expect(!retries14)
        #expect(state.feedURL == Self.primary)
    }

    @Test func withoutAFallbackTheErrorShowsAndNothingRetries() throws {
        var state = try Self.fallback(withBackup: false)
        let hidden15 = state.shouldHideError(.feedLoad)
        #expect(!hidden15)
        let retries16 = state.cycleDidFinish(.feedLoad)
        #expect(!retries16)
        #expect(state.feedURL == Self.primary)
    }

    @Test func anErrorAfterTheAppcastLoadedIsNotAFeedFailure() throws {
        var state = try Self.fallback()
        state.appcastDidLoad()
        let hidden17 = state.shouldHideError(.feedLoad)
        #expect(!hidden17, "a failed update download reuses SUDownloadError")
        let retries18 = state.cycleDidFinish(.feedLoad)
        #expect(!retries18)
        #expect(state.feedURL == Self.primary)
        let hidden19 = state.shouldHideError(.feedLoad)
        #expect(hidden19, "the next attempt starts without a loaded appcast")
    }

    @Test(arguments: [UpdateCheckFailure.other, nil])
    func otherEndingsKeepTheFeed(failure: UpdateCheckFailure?) throws {
        var state = try Self.fallback()
        let hidden20 = state.shouldHideError(failure)
        #expect(!hidden20)
        let retries21 = state.cycleDidFinish(failure)
        #expect(!retries21)
        #expect(state.feedURL == Self.primary)
        #expect(!state.isRetry)
    }

    @Test(arguments: [
        (UpdateCheckFailure.SparkleCode.appcastParse, UpdateCheckFailure.feedLoad),
        (UpdateCheckFailure.SparkleCode.appcast, .feedLoad),
        (UpdateCheckFailure.SparkleCode.download, .feedLoad),
        (4007, .other),
    ] as [(Int, UpdateCheckFailure)])
    func sparkleErrorsReadAsFailures(code: Int, expected: UpdateCheckFailure) {
        #expect(UpdateCheckFailure(error: Self.sparkleError(code)) == expected)
    }

    @Test func noErrorAndNoUpdateAreNotFailuresAndOtherDomainsAreOther() {
        #expect(UpdateCheckFailure(error: nil) == nil)
        #expect(UpdateCheckFailure(error: Self.sparkleError(UpdateCheckFailure.SparkleCode.noUpdate)) == nil)
        let foreign = NSError(domain: NSURLErrorDomain, code: UpdateCheckFailure.SparkleCode.download)
        #expect(UpdateCheckFailure(error: foreign) == .other)
    }
}
