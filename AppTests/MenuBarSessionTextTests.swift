import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 51: the menu bar's state, duration, icon and footer texts in English and Vietnamese, from the `MenuBar` table
/// of each `.lproj` (a row's own texts, step 52: `MenuBarRowTextTests`).
struct MenuBarSessionTextTests {
    private static let start = ContinuousClock.now
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private static func snapshot(_ rows: [MenuBarTabFacts]) -> MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(
            projects: [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: rows)],
            moment: MenuBarMoment(instant: start, date: Date(timeIntervalSinceReferenceDate: 0))
        )
    }

    private static func facts(_ state: TerminalAgentState) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: "t", agent: .claude, agentState: state, bellMarked: false, stateSince: nil,
            seenSince: nil
        )
    }

    @Test(arguments: [
        ("en", "Working", "Working, 40%", "Needs you", "Idle", "Error"),
        ("vi", "Đang xử lý", "Đang xử lý, 40%", "Đang chờ bạn", "Đang nghỉ", "Lỗi"),
    ])
    func states(
        language: String, working: String, progress: String, needsYou: String, idle: String, error: String
    ) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let text = { (state: MenuBarSessionState) in MenuBarSessionText.state(state, bundle: bundle, locale: locale) }
        #expect(text(.working(progress: nil)) == working)
        #expect(text(.working(progress: 40)) == progress)
        #expect(text(.needsYou(reason: nil)) == needsYou)
        #expect(text(.needsYou(reason: .permission)) == needsYou)
        #expect(text(.idle) == idle)
        #expect(text(.error) == error)
    }

    @Test(arguments: [
        ("en", "less than a minute", "2 min", "1 h", "1 h 5 min"),
        ("vi", "chưa tới một phút", "2 phút", "1 giờ", "1 giờ 5 phút"),
    ])
    func durations(language: String, under: String, minutes: String, hour: String, hourMinutes: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let text = { (seconds: Int64) in
            MenuBarSessionText.duration(.seconds(seconds), bundle: bundle, locale: locale)
        }
        #expect(text(59) == under)
        #expect(text(179) == minutes)
        #expect(text(3600) == hour)
        #expect(text(3930) == hourMinutes)
    }

    @Test(arguments: [
        ("en", "Kite: no AI sessions", "Kite: 1 AI session", "Kite: 2 AI sessions, 1 needs you"),
        ("vi", "Kite: không có phiên AI nào", "Kite: 1 phiên AI", "Kite: 2 phiên AI, 1 đang chờ bạn"),
    ])
    func iconLabels(language: String, none: String, one: String, attention: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let label = { (snapshot: MenuBarSessionsSnapshot) in
            MenuBarSessionText.iconLabel(snapshot, appName: "Kite", bundle: bundle, locale: locale)
        }
        #expect(label(.empty) == none)
        #expect(label(Self.snapshot([Self.facts(.working(progress: nil))])) == one)
        #expect(label(Self.snapshot([Self.facts(.idle), Self.facts(.needsAttention)])) == attention)
    }

    @Test(arguments: [
        ("en", "No AI sessions running", "New AI Session", "Open Kite", "Open a project to start an AI session"),
        ("vi", "Không có phiên AI nào đang chạy", "Phiên AI mới", "Mở Kite", "Hãy mở một dự án để bắt đầu phiên AI"),
    ])
    func popoverTexts(language: String, empty: String, newSession: String, open: String, hint: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        #expect(MenuBarSessionText.empty(bundle: bundle, locale: locale) == empty)
        #expect(MenuBarSessionText.newSession(bundle: bundle, locale: locale) == newSession)
        #expect(MenuBarSessionText.openApp(appName: "Kite", bundle: bundle, locale: locale) == open)
        #expect(MenuBarSessionText.noProjectHint(bundle: bundle, locale: locale) == hint)
    }
}
