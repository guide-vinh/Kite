import Foundation
@testable import Kite
import Testing

/// The ladder of git spec §2 with an injected clock and calendar, in both languages.
struct BranchRelativeDateTests {
    private static let zone = TimeZone(secondsFromGMT: 0) ?? .current
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// 2026-11-06 15:00 UTC.
    private static let now = calendar.date(from: DateComponents(
        year: 2026, month: 11, day: 6, hour: 15
    )) ?? .distantPast

    private func text(_ date: Date, now: Date = now, language: String = "en") throws -> String {
        try BranchRelativeDate.text(
            date, now: now, calendar: Self.calendar, bundle: LocalizationBundle.bundle(for: language),
            locale: Locale(identifier: language)
        )
    }

    private func ago(minutes: Int) -> Date {
        Self.now.addingTimeInterval(-Double(minutes) * 60)
    }

    private func ago(days: Int) -> Date {
        Self.calendar.date(byAdding: .day, value: -days, to: Self.now) ?? .distantPast
    }

    @Test func minutes() throws {
        #expect(try text(ago(minutes: 2)) == "2 min ago")
        #expect(try text(ago(minutes: 59)) == "59 min ago")
        #expect(try text(ago(minutes: 2), language: "vi") == "2 phút trước")
    }

    /// Under a minute, and a commit date ahead of this clock, never read "0 min".
    @Test func justNowAndTheFutureReadOneMinute() throws {
        #expect(try text(Self.now) == "1 min ago")
        #expect(try text(Self.now.addingTimeInterval(3600)) == "1 min ago")
    }

    @Test func hoursWithinTheDay() throws {
        #expect(try text(ago(minutes: 60)) == "1 h ago")
        #expect(try text(ago(minutes: 14 * 60)) == "14 h ago")
        #expect(try text(ago(minutes: 60), language: "vi") == "1 giờ trước")
    }

    @Test func yesterdayIsTheCalendarDayBefore() throws {
        #expect(try text(ago(minutes: 16 * 60)) == "Yesterday") // 23:00 the day before.
        #expect(try text(ago(days: 1)) == "Yesterday")
        #expect(try text(ago(days: 1), language: "vi") == "Hôm qua")
    }

    /// Past midnight, a commit half an hour old is still "30 min ago", not "Yesterday".
    @Test func minutesWinAcrossMidnight() throws {
        let night = Self.calendar.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 0, minute: 10))
        let now = try #require(night)
        #expect(try text(now.addingTimeInterval(-30 * 60), now: now) == "30 min ago")
    }

    @Test func daysThenLastWeek() throws {
        #expect(try text(ago(days: 2)) == "2 days ago")
        #expect(try text(ago(days: 6)) == "6 days ago")
        #expect(try text(ago(days: 6), language: "vi") == "6 ngày trước")
        #expect(try text(ago(days: 7)) == "Last week")
        #expect(try text(ago(days: 13)) == "Last week")
        #expect(try text(ago(days: 7), language: "vi") == "Tuần trước")
    }

    @Test func thenTheShortDate() throws {
        let date = ago(days: 14) // 2026-10-23.
        let english = try text(date)
        #expect(english.contains("Oct"))
        #expect(english.contains("23"))
        #expect(try text(date, language: "vi").contains("23"))
    }
}
