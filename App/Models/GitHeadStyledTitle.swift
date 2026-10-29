import Foundation
import SwiftUI

/// The git panel header's HEAD text as an attributed string: the localized title of `GitHeadDisplay`, with the
/// commit hash of a detached HEAD in `hashFont` (SF Mono). The hash is located inside the localized text, so a
/// language can place it anywhere.
enum GitHeadStyledTitle {
    static func text(
        for head: GitHeadDisplay,
        hashFont: Font,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> AttributedString {
        var result = AttributedString(head.title(bundle: bundle, locale: locale))
        if case let .detached(shortID) = head, !shortID.isEmpty, let range = result.range(of: shortID) {
            result[range].font = hashFont
        }
        return result
    }
}
