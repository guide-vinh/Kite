import Foundation

/// The account usage's texts in the menu bar (icon, panel, VoiceOver), from the `MenuBar` string table. Pure; `bundle`
/// selects the table, `locale` and `timeZone` format the numbers and times.
struct MenuBarUsageText {
    var bundle: Bundle = .main
    var locale: Locale = .current
    var timeZone: TimeZone = .current

    private static let full = 100.0
    private static let partSeparator = ", "

    // MARK: Panel

    /// "Claude usage".
    func header(_ tool: TerminalAgentKind) -> String {
        let name = switch tool {
        case .claude: text("menuBar.usage.tool.claude")
        case .codex: text("menuBar.usage.tool.codex")
        }
        return format("menuBar.usage.header", defaultValue: "\(name) usage")
    }

    /// "5 hours", "Week".
    func title(_ kind: MenuBarUsageWindow.Kind) -> String {
        switch kind {
        case .fiveHours: text("menuBar.usage.fiveHours")
        case .week: text("menuBar.usage.week")
        }
    }

    /// "62%"; a dash for a window that has reset.
    func percent(_ window: MenuBarUsageWindow) -> String {
        window.percent.map(percent) ?? text("menuBar.usage.unknown")
    }

    /// "Resets 4:40 PM", "Resets Thu 10:00 AM" (the week); "Reset 4:40 PM" once it has.
    func reset(_ window: MenuBarUsageWindow) -> String {
        let time = window.kind == .week ? weekdayTime(window.resetsAt) : time(window.resetsAt)
        return window.percent == nil
            ? format("menuBar.usage.hasReset", defaultValue: "Reset \(time)")
            : format("menuBar.usage.resets", defaultValue: "Resets \(time)")
    }

    /// "Updated at 12:20 PM"; with the weekday on another day than `now`.
    func updated(_ date: Date, now: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = calendar.isDate(date, inSameDayAs: now) ? time(date) : weekdayTime(date)
        return format("menuBar.usage.updated", defaultValue: "Updated at \(time)")
    }

    var noDataTitle: String {
        text("menuBar.usage.noData.title")
    }

    var noData: String {
        text("menuBar.usage.noData")
    }

    // MARK: Icon

    /// "62%", "~62%" (old), "Week 92%", "Week ~92%".
    func status(_ number: MenuBarUsageNumber) -> String {
        var value = percent(number.percent)
        if number.isStale {
            value = format("menuBar.usage.status.stale", defaultValue: "~\(value)")
        }
        return switch number.kind {
        case .fiveHours: value
        case .week: format("menuBar.usage.status.week", defaultValue: "Week \(value)")
        }
    }

    var statusSeparator: String {
        text("menuBar.usage.status.separator")
    }

    // MARK: VoiceOver

    /// The icon's label: the sessions, then each number shown with its tool and window.
    func iconLabel(
        sessions: String, numbers: [MenuBarUsageNumber], accounts: [MenuBarUsageAccount], now: Date
    ) -> String {
        let parts = numbers.compactMap { number -> String? in
            guard let account = accounts.first(where: { $0.tool == number.tool }),
                  let window = account.window(number.kind)
            else {
                return nil
            }
            return label(window, of: account, now: now)
        }
        return ([sessions] + parts).joined(separator: Self.partSeparator)
    }

    /// A window's label: "Claude usage, 5 hours: 91%, near the limit, Resets 4:40 PM, Updated at 12:20 PM".
    func label(_ window: MenuBarUsageWindow, of account: MenuBarUsageAccount, now: Date) -> String {
        let header = header(account.tool)
        let title = title(window.kind)
        let value = window.percent.map(percent) ?? text("menuBar.usage.accessibility.unknown")
        let parts: [String?] = [
            format("menuBar.usage.accessibility", defaultValue: "\(header), \(title): \(value)"),
            window.isNearLimit ? text("menuBar.usage.accessibility.near") : nil,
            reset(window),
            account.updatedAt.map { updated($0, now: now) },
        ]
        return parts.compactMap(\.self).joined(separator: Self.partSeparator)
    }

    // MARK: Private

    private func percent(_ value: Int) -> String {
        (Double(value) / Self.full).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    private func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).hour().minute())
    }

    private func weekdayTime(_ date: Date) -> String {
        let weekday = date.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).weekday(.abbreviated))
        return format("menuBar.usage.weekdayTime", defaultValue: "\(weekday) \(time(date))")
    }

    private func text(_ key: String.LocalizationValue) -> String {
        MenuBarSessionText.text(key, bundle: bundle, locale: locale)
    }

    private func format(_ key: StaticString, defaultValue: String.LocalizationValue) -> String {
        String(
            localized: key,
            defaultValue: defaultValue,
            table: MenuBarSessionText.table,
            bundle: bundle,
            locale: locale
        )
    }
}
