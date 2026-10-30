import Foundation
@testable import Kite
import Testing

/// The Get Info "Modified" value: a named day ("Today at 10:42") for today and yesterday, the abbreviated date
/// otherwise. Fixed clock, locale and time zone; no machine state.
struct ModifiedDateTextTests {
    private let utc = TimeZone(identifier: "UTC") ?? .gmt
    /// 2026-10-30 15:00:00 UTC.
    private let now = Date(timeIntervalSince1970: 1_793_372_400)
    private let englishPattern = "%1$@ at %2$@"
    private let secondsPerDay: TimeInterval = 86400

    private func date(hour: Int, minute: Int, dayOffset: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let day = calendar.startOfDay(for: now).addingTimeInterval(TimeInterval(dayOffset) * secondsPerDay)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func text(_ date: Date, _ locale: String, pattern: String? = nil, zone: TimeZone? = nil) -> String {
        ModifiedDateText.text(
            for: date,
            now: now,
            locale: Locale(identifier: locale),
            timeZone: zone ?? utc,
            dayTimePattern: pattern ?? englishPattern
        )
    }

    @Test func todayIsNamedWithTheTime() {
        #expect(text(date(hour: 10, minute: 42), "en_GB") == "Today at 10:42")
    }

    @Test func todayUsesTheLocaleClock() {
        let value = text(date(hour: 10, minute: 42), "en_US")
        #expect(value.hasPrefix("Today at 10:42"))
        #expect(value.contains("AM"))
    }

    @Test func yesterdayIsNamed() {
        #expect(text(date(hour: 23, minute: 5, dayOffset: -1), "en_GB") == "Yesterday at 23:05")
    }

    @Test func olderDatesUseTheAbbreviatedDate() {
        let value = text(date(hour: 9, minute: 0, dayOffset: -3), "en_US")
        #expect(value.contains("Oct 27, 2026"))
        #expect(!value.contains("Today"))
        #expect(!value.contains("Yesterday"))
    }

    @Test func futureDatesAreNotNamed() {
        let value = text(date(hour: 9, minute: 0, dayOffset: 1), "en_US")
        #expect(value.contains("Oct 31, 2026"))
    }

    @Test func vietnameseNamesTheDayInVietnamese() {
        let value = text(date(hour: 10, minute: 42), "vi_VN", pattern: "%1$@ lúc %2$@")
        #expect(value.hasPrefix("Hôm nay lúc"))
        #expect(value.contains("10:42"))
    }

    @Test func dayBoundariesFollowTheTimeZone() {
        // 2026-10-30 02:00 UTC is 2026-10-29 22:00 in New York, where `now` (15:00 UTC) is still 2026-10-30.
        let newYork = TimeZone(identifier: "America/New_York") ?? utc
        #expect(text(date(hour: 2, minute: 0), "en_GB", zone: newYork) == "Yesterday at 22:00")
    }

    @Test func theCatalogPatternIsLocalized() {
        let pattern = ModifiedDateText.dayTimePattern
        #expect(pattern != "detail.modified.dayTime")
        #expect(pattern.contains("%1$@"))
        #expect(pattern.contains("%2$@"))
    }
}
