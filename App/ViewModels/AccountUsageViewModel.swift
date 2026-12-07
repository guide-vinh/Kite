import CoreKit
import Foundation
import Observation

/// The AI tools' account usage in the menu bar. Reads the local reports (`AccountUsageReading`) while the icon is
/// shown (`setReading(_:)`, from `MenuBarSessionsViewModel`): every `Timing.accountUsageRefresh`, when the panel
/// opens, and at the moment a window resets, so a value is never shown past its window.
@MainActor
@Observable
final class AccountUsageViewModel {
    /// Whether the percentage stands beside the icon (Settings → General, `AppSettings.menuBarShowsUsage`).
    var showsNumber: Bool {
        didSet {
            if showsNumber != oldValue {
                store.set(showsNumber, for: AppSettings.menuBarShowsUsage)
            }
        }
    }

    /// The time the usage is judged at: old values, windows that have reset.
    private(set) var now: Date
    private var usage: [AgentToolKind: AccountUsage] = [:]

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let reader: (any AccountUsageReading)?
    @ObservationIgnored private let clock: @MainActor () -> Date
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private let reading = RepeatingTickTaskHolder()

    /// - Parameter reader: `nil` reads nothing (tests and renders without usage).
    init(
        store: any SettingsStore,
        reader: (any AccountUsageReading)?,
        clock: @escaping @MainActor () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.store = store
        self.reader = reader
        self.clock = clock
        self.sleep = sleep
        showsNumber = store.value(for: AppSettings.menuBarShowsUsage)
        now = clock()
    }

    deinit {
        reading.replace(with: nil)
    }

    /// The tools with something current to show, Claude Code first.
    var accounts: [MenuBarUsageAccount] {
        TerminalAgentKind.allCases.compactMap { tool in
            usage[tool.toolKind].flatMap { MenuBarUsageAccount(tool: tool, usage: $0, now: now) }
        }
    }

    /// The percentages beside the icon; none while Settings hides them.
    var numbers: [MenuBarUsageNumber] {
        showsNumber ? MenuBarUsageNumber.shown(of: accounts) : []
    }

    /// Starts or stops the reading (the icon is shown or not).
    func setReading(_ isOn: Bool) {
        guard isOn, reader != nil else {
            reading.replace(with: nil)
            return
        }
        guard !reading.isSet else {
            return
        }
        reading.replace(with: Task { [weak self, sleep] in
            while !Task.isCancelled {
                await self?.refresh()
                guard let pause = self?.pauseBeforeNextRead else {
                    return // Released.
                }
                do {
                    try await sleep(pause)
                } catch {
                    return // Cancelled: the icon was hidden.
                }
            }
        })
    }

    /// Reads the reports now.
    func refresh() async {
        // The time first: a window that has just reset is gone from the menu bar before the files are read.
        advance()
        guard let next = await reader?.usage() else {
            return
        }
        if next != usage {
            usage = next
        }
        advance()
    }

    /// Until the next read: the interval, or less when a window resets before that.
    var pauseBeforeNextRead: Duration {
        let now = clock()
        let resets = usage.values.flatMap { [$0.fiveHours?.resetsAt, $0.week?.resetsAt] }.compactMap(\.self)
        guard let next = resets.filter({ $0 > now }).min() else {
            return Timing.accountUsageRefresh
        }
        return min(Timing.accountUsageRefresh, .seconds(next.timeIntervalSince(now)))
    }

    private func advance() {
        now = clock()
    }
}
