import Foundation

/// The Get Info "Modified" value in the locale's relative date style, as the Kite Sky design ("Today at 10:42"):
/// today and yesterday are named by the locale ("Today", "Hôm nay"), joined to the short time by the localized
/// `detail.modified.dayTime` pattern; any other day is the abbreviated date with the short time. Pure: the clock,
/// locale and time zone are inputs.
enum ModifiedDateText {
    /// Day offsets (relative to `now`) that are named instead of dated: yesterday and today.
    private static let namedDayOffsets: ClosedRange<Int> = -1 ... 0

    /// The localized "<day> at <time>" pattern (`%1$@` day, `%2$@` time).
    static var dayTimePattern: String {
        String(localized: "detail.modified.dayTime", table: "Workspace")
    }

    static func text(
        for date: Date,
        now: Date,
        locale: Locale,
        timeZone: TimeZone,
        dayTimePattern: String = Self.dayTimePattern
    ) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let offset = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day
        guard let offset, namedDayOffsets.contains(offset) else {
            var style = Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
            style.timeZone = timeZone
            return date.formatted(style)
        }
        var timeStyle = Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)
        timeStyle.timeZone = timeZone
        return String(
            format: dayTimePattern,
            locale: locale,
            dayName(offset: offset, locale: locale),
            date.formatted(timeStyle)
        )
    }

    /// "Today" / "Yesterday" in `locale`, capitalized as the start of a sentence.
    private static func dayName(offset: Int, locale: Locale) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.dateTimeStyle = .named
        formatter.formattingContext = .beginningOfSentence
        return formatter.localizedString(from: DateComponents(day: offset))
    }
}
