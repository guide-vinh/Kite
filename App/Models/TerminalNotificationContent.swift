import CoreKit
import Foundation

/// The text of one background notification (brief 50-peer-5 item 4): the title names the project and the tab; the
/// body is the program's text, "Bell", or "Command finished (exit N) after M s". No command text ever, unless the
/// program sent it in its OSC 9 / 777 text. `bundle` and `locale` select the language (tests).
struct TerminalNotificationContent: Sendable, Equatable {
    let title: String
    let subtitle: String?
    let body: String

    init(
        event: TerminalAttentionEvent,
        projectName: String,
        tabTitle: String,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) {
        title = String(
            localized: "terminal.notification.title", defaultValue: "\(projectName) — \(tabTitle)",
            table: "Terminal", bundle: bundle, locale: locale
        )
        switch event {
        case .bell:
            subtitle = nil
            body = String(localized: "terminal.notification.bell", table: "Terminal", bundle: bundle, locale: locale)
        case let .message(message):
            subtitle = message.title
            body = message.body.isEmpty
                ? String(
                    localized: "terminal.notification.attention",
                    table: "Terminal",
                    bundle: bundle,
                    locale: locale
                )
                : message.body
        case let .commandFinished(exitStatus, seconds):
            subtitle = nil
            body = String(
                localized: "terminal.notification.commandFinished",
                defaultValue: "Command finished (exit \(Int(exitStatus))) after \(seconds) s",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
    }
}
