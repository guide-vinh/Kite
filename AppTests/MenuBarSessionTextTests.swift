import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 51: every menu bar text in English and Vietnamese, from the `MenuBar` table of each `.lproj`.
struct MenuBarSessionTextTests {
    private static let start = ContinuousClock.now
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private static func row(
        state: TerminalAgentState, bell: Bool = false, agent: TerminalAgentKind = .claude, since: Int?
    ) -> MenuBarSessionRow {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "fix the login", agent: agent, agentState: state, bellMarked: bell,
            stateSince: since.map { start + .seconds($0) }, seenSince: nil
        )
        return MenuBarSessionRow(project: MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [tab]), tab: tab)
    }

    private static func snapshot(_ rows: [MenuBarTabFacts]) -> MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: rows)])
    }

    private static func facts(_ state: TerminalAgentState) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: "t", agent: .claude, agentState: state, bellMarked: false, stateSince: nil,
            seenSince: nil
        )
    }

    @Test(arguments: [
        ("en", "Working", "Working, 40%", "Needs you", "Idle"),
        ("vi", "Đang xử lý", "Đang xử lý, 40%", "Đang chờ bạn", "Đang nghỉ"),
    ])
    func states(language: String, working: String, progress: String, needsYou: String, idle: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let text = { (state: MenuBarSessionState) in MenuBarSessionText.state(state, bundle: bundle, locale: locale) }
        #expect(text(.working(progress: nil)) == working)
        #expect(text(.working(progress: 40)) == progress)
        #expect(text(.needsYou) == needsYou)
        #expect(text(.idle) == idle)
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
        (
            "en", "Working · 2 min", "Needs you",
            "Claude Code in harbor, fix the login, Working, 2 min",
            "Codex in harbor, fix the login, Idle"
        ),
        (
            "vi", "Đang xử lý · 2 phút", "Đang chờ bạn",
            "Claude Code trong harbor, fix the login, Đang xử lý, 2 phút",
            "Codex trong harbor, fix the login, Đang nghỉ"
        ),
    ])
    func rows(language: String, detail: String, noTime: String, label: String, codexLabel: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let now = Self.start + .seconds(150)
        let working = Self.row(state: .working(progress: nil), since: 30)
        #expect(MenuBarSessionText.detail(of: working, now: now, bundle: bundle, locale: locale) == detail)
        let bell = Self.row(state: .idle, bell: true, since: nil)
        #expect(MenuBarSessionText.detail(of: bell, now: now, bundle: bundle, locale: locale) == noTime)
        #expect(MenuBarSessionText.accessibilityLabel(of: working, now: now, bundle: bundle, locale: locale) == label)
        let codex = Self.row(state: .idle, agent: .codex, since: nil)
        #expect(
            MenuBarSessionText.accessibilityLabel(of: codex, now: now, bundle: bundle, locale: locale) == codexLabel
        )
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
