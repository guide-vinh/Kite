import CoreKit
import Foundation

/// "↑2 ↓1", "↑2" or "↓1": the non-zero counts of commits ahead of and behind the upstream, locale-formatted; `nil` in
/// sync (both zero), so nothing is drawn. The line shows only what needs action.
enum AheadBehindText {
    static func text(_ aheadBehind: GitAheadBehind, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        let ahead = CountFormatting.text(aheadBehind.ahead, locale: locale)
        let behind = CountFormatting.text(aheadBehind.behind, locale: locale)
        switch (aheadBehind.ahead > 0, aheadBehind.behind > 0) {
        case (true, true):
            return String(
                localized: "git.aheadBehind", defaultValue: "↑\(ahead) ↓\(behind)",
                table: "Workspace", bundle: bundle, locale: locale
            )
        case (true, false):
            return String(
                localized: "git.ahead", defaultValue: "↑\(ahead)", table: "Workspace", bundle: bundle, locale: locale
            )
        case (false, true):
            return String(
                localized: "git.behind", defaultValue: "↓\(behind)", table: "Workspace", bundle: bundle, locale: locale
            )
        case (false, false):
            return nil
        }
    }
}
