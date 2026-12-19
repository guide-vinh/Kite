import CoreKit
import Foundation

/// What went wrong with a Coordinator dashboard action (HUBV2), shown in the hub window's banner.
enum HubDashboardError: Error, LocaleMessageError, Equatable {
    /// Claude Code did not become ready in the hub's Coordinator tab in time (after the Coordinator was started), so
    /// the draft was not typed.
    case coordinatorNotRunning

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .coordinatorNotRunning:
            String(
                localized: "hubDashboard.error.notRunning",
                table: HubDashboardText.table,
                bundle: bundle,
                locale: locale
            )
        }
    }
}
