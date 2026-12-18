import Foundation
@testable import Kite
import Testing

/// HUBV2: the dashboard's texts in English and Vietnamese, the summary's plurals, and the Window menu item.
@MainActor
struct HubDashboardTextTests {
    private static func row(_ state: HubSupervisorState) -> HubSupervisorRow {
        HubSupervisorRow(
            name: UUID().uuidString, folder: nil, state: state, doing: nil, taskID: nil, taskTitle: nil, branch: nil,
            updated: nil, isDirect: false, problem: nil, session: nil, decisions: []
        )
    }

    @Test func summaryNamesTheStatesThatHaveRows() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let snapshot = HubDashboardSnapshot(rows: [
            Self.row(.working(progress: nil)), Self.row(.needsYou), Self.row(.needsYou), Self.row(.notOpen),
        ])
        let en = Locale(identifier: "en")
        #expect(HubDashboardText
            .summary(snapshot, bundle: english, locale: en) == "1 working · 2 need you · 1 not open")
        #expect(HubDashboardText.summary(HubDashboardSnapshot(rows: [Self.row(.needsYou)]), bundle: english, locale: en)
            == "1 needs you")
        #expect(HubDashboardText.summary(snapshot, bundle: vietnamese, locale: Locale(identifier: "vi"))
            == "1 đang xử lý · 2 chờ bạn · 1 chưa mở")
    }

    @Test func statesActionsAndReasonsAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(HubDashboardText.state(.blocked, bundle: english) == "Blocked")
        #expect(HubDashboardText.state(.notOpen, bundle: vietnamese) == "Chưa mở")
        #expect(HubDashboardText.action(.answer, bundle: english) == "Answer in Coordinator")
        #expect(HubDashboardText.action(.start, bundle: vietnamese) == "Mở Supervisor")
        #expect(HubDashboardText.problem(.missing, bundle: english) == "STATUS.md is missing")
        #expect(HubDashboardText
            .problem(.tooLarge, file: "ledger.md", bundle: vietnamese) == "ledger.md quá lớn, không đọc")
        #expect(ShortcutAction.toggleCoordinatorDashboard.title(bundle: english) == "Coordinator Dashboard")
        #expect(ShortcutAction.toggleCoordinatorDashboard.title(bundle: vietnamese) == "Bảng điều phối")
    }

    @Test func theDraftIsOneLine() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let draft = HubDashboardText.answerDraft(project: "harbor", decision: "Relax two\ntolerances?", bundle: english)
        #expect(draft == "About harbor's decision “Relax two tolerances?”: ")
        #expect(HubDashboardError.coordinatorNotRunning.message(locale: Locale(identifier: "vi"))
            .contains("agent tổng"))
    }

    @Test func footerSaysHowFreshTheFilesAre() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let read = Date(timeIntervalSince1970: 1000)
        let en = Locale(identifier: "en")
        #expect(HubDashboardText.footer(readAt: read, now: read + 30, isReading: false, bundle: english, locale: en)
            == "ledger.md · STATUS.md · read just now")
        #expect(HubDashboardText.footer(readAt: read, now: read + 180, isReading: false, bundle: english, locale: en)
            == "ledger.md · STATUS.md · read 3 min ago")
        #expect(HubDashboardText.footer(readAt: nil, now: read, isReading: false, bundle: english, locale: en)
            == "ledger.md · STATUS.md · reading…")
    }

    @Test func theShortcutIsTheSameInBothPresetsWithoutConflict() {
        let key = Shortcut(key: "d", modifiers: [.control, .option, .command])
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(keymap.shortcut(for: .toggleCoordinatorDashboard) == key)
            #expect(keymap.bindings.filter { $0.shortcut == key }.map(\.action) == [.toggleCoordinatorDashboard])
            #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(key))
            #expect(keymap.conflicts().isEmpty)
        }
    }

    @Test func oneWindowMenuItemSitsDirectlyAboveCoordinator() async throws {
        let items = try await MainMenuProbe.items(key: "d", modifiers: [.control, .option, .command])
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == ShortcutAction.toggleCoordinatorDashboard.title())
        let menu = try #require(item.menu)
        let coordinator = try #require(
            try await MainMenuProbe.items(key: "a", modifiers: [.control, .option, .command]).first
        )
        #expect(coordinator.menu === menu)
        #expect(menu.index(of: item) + 1 == menu.index(of: coordinator))
    }
}
