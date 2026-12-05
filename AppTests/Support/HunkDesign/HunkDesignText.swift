import Foundation
@testable import Kite

/// The HUNKS strings (`Git.xcstrings`) in one language, as the prototypes and the wiring will read them.
struct HunkDesignText {
    let locale: Locale

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    var stage: String {
        String(localized: "git.hunk.stage", table: "Git", bundle: bundle, locale: locale)
    }

    var unstage: String {
        String(localized: "git.hunk.unstage", table: "Git", bundle: bundle, locale: locale)
    }

    var discard: String {
        String(localized: "git.hunk.discard", table: "Git", bundle: bundle, locale: locale)
    }

    var discardTitle: String {
        String(localized: "git.hunk.discard.title", table: "Git", bundle: bundle, locale: locale)
    }

    var discardAction: String {
        String(localized: "git.hunk.discard.action", table: "Git", bundle: bundle, locale: locale)
    }

    func discardMessage(from first: Int, to last: Int, file: String) -> String {
        String(
            localized: "git.hunk.discard.message \(first) \(last) \(file)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    func position(_ index: Int, of count: Int) -> String {
        String(localized: "git.hunk.position \(index) \(count)", table: "Git", bundle: bundle, locale: locale)
    }
}
