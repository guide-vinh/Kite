import Foundation

/// How an update check ended, as far as the feed fallback cares (ADR 2026-12-03 update-feed-fallback): Sparkle's
/// error, read only by its domain and code so the decision stays free of Sparkle and testable.
enum UpdateCheckFailure: Equatable, Sendable {
    /// The feed could not be downloaded, parsed or validated.
    case feedLoad
    /// Any other error (a failed update download, a cancelled installation, a configuration error, ...).
    case other

    /// Sparkle's error domain and the codes it uses for a feed that did not load (`SUErrors.h` of Sparkle 2.9.1:
    /// `SUAppcastParseError`, `SUAppcastError`, `SUDownloadError`; `SUAppcastDriver` reports a feed's HTTP 404 as
    /// `SUDownloadError`). `SUDownloadError` also covers a failed update archive download, so the caller only counts
    /// `.feedLoad` while no appcast has loaded in the check.
    enum SparkleCode {
        static let domain = "SUSparkleErrorDomain"
        static let appcastParse = 1000
        static let noUpdate = 1001
        static let appcast = 1002
        static let download = 2001
        static let feedLoad: Set<Int> = [appcastParse, appcast, download]
    }

    /// The failure an error stands for; nil for no error and for Sparkle's "no update found", which is a success.
    init?(error: Error?) {
        guard let error else { return nil }
        let nsError = error as NSError
        guard nsError.domain == SparkleCode.domain else {
            self = .other
            return
        }
        if nsError.code == SparkleCode.noUpdate {
            return nil
        }
        self = SparkleCode.feedLoad.contains(nsError.code) ? .feedLoad : .other
    }
}
