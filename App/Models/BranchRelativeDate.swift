import Foundation

/// A branch row's trailing date (git spec §2): "2 min ago", "1 h ago", "Yesterday", "2 days ago", "Last week", then the
/// short date. Minutes and hours count elapsed time; the rest counts calendar days, so a commit from last night is
/// "Yesterday" even if it is only 10 hours old, unless that is still under an hour. Pure: `now` and `calendar` are
/// given.
enum BranchRelativeDate {
    private static let minutesPerHour = 60
    private static let secondsPerMinute = 60.0
    /// The ladder's end: a commit this many days old or more shows its date.
    private static let firstDayOfShortDate = 14
    private static let firstDayOfLastWeek = 7

    static func text(
        _ date: Date,
        now: Date,
        calendar: Calendar,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        let minutes = max(Int(now.timeIntervalSince(date) / secondsPerMinute), 1)
        if minutes < minutesPerHour {
            return String(
                localized: "git.relative.minutes", defaultValue: "\(minutes) min ago",
                table: "Git", bundle: bundle, locale: locale
            )
        }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day ?? 0
        return text(days: days, minutes: minutes, date: date, calendar: calendar, bundle: bundle, locale: locale)
    }

    private static func text(
        days: Int, minutes: Int, date: Date, calendar: Calendar, bundle: Bundle, locale: Locale
    ) -> String {
        switch days {
        case ...0:
            let hours = minutes / minutesPerHour
            return String(
                localized: "git.relative.hours", defaultValue: "\(hours) h ago",
                table: "Git", bundle: bundle, locale: locale
            )
        case 1:
            return String(localized: "git.relative.yesterday", table: "Git", bundle: bundle, locale: locale)
        case ..<firstDayOfLastWeek:
            return String(
                localized: "git.relative.days", defaultValue: "\(days) days ago",
                table: "Git", bundle: bundle, locale: locale
            )
        case ..<firstDayOfShortDate:
            return String(localized: "git.relative.lastWeek", table: "Git", bundle: bundle, locale: locale)
        default:
            return shortDate(date, calendar: calendar, locale: locale)
        }
    }

    private static func shortDate(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar)
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}
