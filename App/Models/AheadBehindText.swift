import CoreKit
import Foundation

/// "↑2 ↓1": commits ahead of and behind the upstream, with locale-formatted counts.
enum AheadBehindText {
    static func text(_ aheadBehind: GitAheadBehind, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let ahead = CountFormatting.text(aheadBehind.ahead, locale: locale)
        let behind = CountFormatting.text(aheadBehind.behind, locale: locale)
        return String(
            localized: "git.aheadBehind",
            defaultValue: "↑\(ahead) ↓\(behind)",
            table: "Workspace",
            bundle: bundle,
            locale: locale
        )
    }
}
