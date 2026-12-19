import CoreKit
import Foundation
@testable import Kite
import Testing

/// The account usage beside the menu bar icon and in its panel: which percentage shows in each state, its text in
/// English and Vietnamese, and what VoiceOver says.
struct MenuBarUsageTests {
    private static func text(_ language: String) throws -> MenuBarUsageText {
        try MenuBarUsageText(
            bundle: LocalizationBundle.bundle(for: language), locale: Locale(identifier: language),
            timeZone: AccountUsageSample.timeZone
        )
    }

    private static func content(
        _ sample: AccountUsageSample, state: MenuBarIconState = .idle, language: String = "en"
    ) throws -> MenuBarStatusItemContent {
        try MenuBarStatusItemContent(
            state: state, numbers: MenuBarUsageNumber.shown(of: sample.accounts), accessibilityLabel: "",
            text: text(language)
        )
    }

    /// Spaces within a time may be narrow ones, by the system's format data.
    private static func plain(_ text: String) -> String {
        String(text.map { $0.isWhitespace ? " " : $0 })
    }

    // MARK: Icon

    @Test(arguments: [
        (AccountUsageSample.normal, "62%", "62%", false), (.nearLimit, "91%", "91%", true),
        (.stale, "~62%", "~62%", false), (.noData, "", "", false), (.twoTools, "62%", "62%", false),
        (.weekNear, "Week 92%", "Tuần 92%", true), (.bothNear, "91% · Week 96%", "91% · Tuần 96%", true),
        (.weekNearStale, "Week ~92%", "Tuần ~92%", true), (.reset, "", "", false), (.weekOnly, "", "", false),
    ])
    func theIconsNumber(sample: AccountUsageSample, english: String, vietnamese: String, bold: Bool) throws {
        let content = try Self.content(sample)
        #expect(content.segments.map(\.text).joined() == english)
        #expect(content.segments.contains(where: \.isBold) == bold)
        #expect(!content.isDimmed)
        #expect(try Self.content(sample, language: "vi").segments.map(\.text).joined() == vietnamese)
        let attention = try Self.content(sample, state: .attention)
        #expect(attention.segments.map(\.text) == content.segments.map(\.text), "the same numbers")
        #expect(attention.isDimmed && !attention.segments.contains(where: \.isBold), "but the bell leads")
    }

    @Test func withTwoToolsTheHigherFiveHoursAndTheNearWeekOfEitherCount() throws {
        let now = AccountUsageSample.now
        let claude = try #require(MenuBarUsageAccount(
            tool: .claude, usage: AccountUsageSample.account(fiveHours: 20, week: 30), now: now
        ))
        let codex = try #require(MenuBarUsageAccount(
            tool: .codex, usage: AccountUsageSample.account(fiveHours: 24, week: 83), now: now
        ))
        let near = MenuBarUsageNumber.shown(of: [claude, codex])
        #expect(near.map(\.tool) == [.codex] && near.map(\.kind) == [.week])
        let calm = try #require(MenuBarUsageAccount(
            tool: .codex, usage: AccountUsageSample.account(fiveHours: 24, week: 79.9), now: now
        ))
        let higher = MenuBarUsageNumber.shown(of: [claude, calm])
        #expect(higher.map(\.percent) == [24] && higher.map(\.kind) == [.fiveHours])
    }

    @Test(arguments: [
        (79.99, 79, false),
        (80, 80, true),
        (99.6, 99, true),
        (100, 100, true),
        (29, 29, false),
        (0, 0, false),
    ])
    func percentagesRoundDownAndNearStartsAtTheThreshold(used: Double, percent: Int, near: Bool) {
        let window = UsageWindow(
            usedPercent: used,
            resetsAt: AccountUsageSample.now + 1,
            seenAt: AccountUsageSample.now
        )
        let shown = MenuBarUsageWindow(.fiveHours, window, now: AccountUsageSample.now)
        #expect(shown.percent == percent)
        #expect(shown.isNearLimit == near)
    }

    // MARK: Time

    @Test func aWindowIsOverFromItsResetTimeOn() throws {
        let usage = AccountUsageSample.account(fiveHours: 91, week: 38)
        let reset = AccountUsageSample.time(hour: 16, minute: 40)
        let before = try #require(MenuBarUsageAccount(tool: .claude, usage: usage, now: reset - 1))
        #expect(before.window(.fiveHours)?.percent == 91)
        let after = try #require(MenuBarUsageAccount(tool: .claude, usage: usage, now: reset))
        #expect(after.window(.fiveHours)?.percent == nil)
        #expect(after.window(.fiveHours)?.isNearLimit == false)
        #expect(MenuBarUsageNumber.shown(of: [after]).isEmpty)
        let allOver = AccountUsageSample.time(day: 3, hour: 10)
        #expect(MenuBarUsageAccount(tool: .claude, usage: usage, now: allOver) == nil, "nothing current: no data")
    }

    @Test func aValueIsOldAfterTheThreshold() {
        let seenAt = AccountUsageSample.time(hour: 14)
        let usage = AccountUsageSample.account(fiveHours: 62, week: 38, seenAt: seenAt)
        let limit = seenAt + Timing.accountUsageStaleAfter
        #expect(MenuBarUsageAccount(tool: .claude, usage: usage, now: limit - 1)?.updatedAt == nil)
        #expect(MenuBarUsageAccount(tool: .claude, usage: usage, now: limit)?.updatedAt == seenAt)
    }

    // MARK: Panel and VoiceOver

    @Test(arguments: [
        (
            "en",
            "Claude usage",
            "Resets 4:40 PM",
            "Resets Thu 10:00 AM",
            "Reset 1:00 PM",
            "Updated at 12:20 PM",
            "Updated at Sun 11:00 PM"
        ),
        (
            "vi",
            "Mức dùng Claude",
            "Đặt lại 16:40",
            "Đặt lại Thứ 5 10:00",
            "Đã đặt lại 13:00",
            "Cập nhật lúc 12:20",
            "Cập nhật lúc CN 23:00"
        ),
    ])
    func thePanelsTexts(
        language: String, header: String, resets: String, week: String, hasReset: String, updated: String,
        updatedYesterday: String
    ) throws {
        let text = try Self.text(language)
        let account = try #require(AccountUsageSample.normal.accounts.first)
        #expect(text.header(.claude) == header)
        #expect(Self.plain(text.reset(account.windows[0])) == resets)
        #expect(Self.plain(text.reset(account.windows[1])).replacingOccurrences(of: "Th 5", with: "Thứ 5") == week)
        let over = try #require(AccountUsageSample.reset.accounts.first)
        #expect(Self.plain(text.reset(over.windows[0])) == hasReset)
        #expect(text.percent(over.windows[0]) == "–")
        let now = AccountUsageSample.now
        #expect(Self.plain(text.updated(AccountUsageSample.time(hour: 12, minute: 20), now: now)) == updated)
        #expect(Self.plain(text.updated(AccountUsageSample.time(hour: -1), now: now)) == updatedYesterday)
    }

    @Test(arguments: [
        (AccountUsageSample.noData, "Kite: no AI sessions"),
        (.normal, "Kite: no AI sessions, Claude usage, 5 hours: 62%, Resets 4:40 PM"),
        (.stale, "Kite: no AI sessions, Claude usage, 5 hours: 62%, Resets 4:40 PM, Updated at 12:20 PM"),
        (.weekNear, "Kite: no AI sessions, Claude usage, Week: 92%, near the limit, Resets Thu 10:00 AM"),
        (
            .bothNear,
            "Kite: no AI sessions, Claude usage, 5 hours: 91%, near the limit, Resets 4:40 PM, "
                + "Claude usage, Week: 96%, near the limit, Resets Thu 10:00 AM"
        ),
    ])
    func theIconsLabel(sample: AccountUsageSample, label: String) throws {
        let spoken = try Self.text("en").iconLabel(
            sessions: "Kite: no AI sessions", numbers: MenuBarUsageNumber.shown(of: sample.accounts),
            accounts: sample.accounts, now: AccountUsageSample.now
        )
        #expect(Self.plain(spoken) == label)
    }

    @Test func aResetWindowAndVietnameseAreSpoken() throws {
        let over = try #require(AccountUsageSample.reset.accounts.first)
        let english = try Self.text("en").label(over.windows[0], of: over, now: AccountUsageSample.now)
        #expect(Self.plain(english) == "Claude usage, 5 hours: not known, Reset 1:00 PM, Updated at 12:20 PM")
        let near = try #require(AccountUsageSample.nearLimit.accounts.first)
        let vietnamese = try Self.text("vi").label(near.windows[0], of: near, now: AccountUsageSample.now)
        #expect(Self.plain(vietnamese) == "Mức dùng Claude, 5 giờ: 91%, gần giới hạn, Đặt lại 16:40")
    }
}
