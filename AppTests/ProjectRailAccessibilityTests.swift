import Foundation
@testable import Kite
import Testing

/// The tile's VoiceOver value and the popover's status lines, in English (and the plural in Vietnamese).
struct ProjectRailAccessibilityTests {
    private static let url = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private let english = Locale(identifier: "en")

    private func item(
        branch: String? = "main",
        changes: Int = 0,
        terminal: Bool = false,
        claude: ProjectClaudeActivity = .none,
        bell: Bool = false
    ) -> ProjectRailItem {
        ProjectRailItem(
            url: Self.url,
            snapshot: ProjectRailSnapshot(branch: branch, changedFileCount: changes, hasBellMark: bell),
            terminal: ProjectTerminalStatus(isTerminalRunning: terminal, claude: claude)
        )
    }

    private func value(_ item: ProjectRailItem, isCurrent: Bool, language: String = "en") throws -> String {
        try ProjectRailAccessibility.value(
            for: item, isCurrent: isCurrent, bundle: LocalizationBundle.bundle(for: language),
            locale: Locale(identifier: language)
        )
    }

    @Test func fullValueInSpecOrder() throws {
        let full = item(changes: 12, terminal: true, claude: .running)
        #expect(try value(full, isCurrent: true)
            == "current project, branch main, 12 uncommitted changes, terminal running, Claude running")
    }

    @Test func singularAndAbsentParts() throws {
        #expect(try value(item(changes: 1), isCurrent: false) == "branch main, 1 uncommitted change")
        #expect(try value(item(), isCurrent: false) == "branch main")
        #expect(try value(item(branch: nil), isCurrent: false).isEmpty)
        #expect(try value(item(branch: nil, terminal: true), isCurrent: true) == "current project, terminal running")
        #expect(try value(item(branch: "Detached at 1a2b3c4", claude: .running), isCurrent: false)
            == "branch Detached at 1a2b3c4, Claude running")
    }

    @Test func vietnameseValueUsesItsCatalog() throws {
        let vietnamese = try value(item(changes: 3, terminal: true), isCurrent: true, language: "vi")
        #expect(vietnamese == "dự án hiện tại, nhánh main, 3 thay đổi chưa commit, terminal đang chạy")
    }

    /// The bell badge (brief 42 Peer 4) is said last, in both languages.
    @Test func bellMarkIsSaidLast() throws {
        let rang = item(changes: 2, terminal: true, bell: true)
        #expect(try value(rang, isCurrent: false)
            == "branch main, 2 uncommitted changes, terminal running, terminal bell rang")
        #expect(try value(item(branch: nil, bell: true), isCurrent: false, language: "vi") == "chuông terminal đã reo")
        #expect(try !value(item(), isCurrent: false).contains("bell"))
    }

    @Test func popoverLines() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let lines = { (item: ProjectRailItem) in
            ProjectRailAccessibility.popoverLines(for: item, bundle: bundle, locale: english).map(\.text)
        }
        #expect(lines(item(changes: 12, terminal: true, claude: .running))
            == ["12 uncommitted changes", "Terminal running", "Claude running"])
        #expect(lines(item()) == ["No uncommitted changes", "No terminal running"])
        #expect(lines(item(branch: nil)) == ["No terminal running"])
        #expect(ProjectRailAccessibility.popoverLines(for: item(changes: 2), bundle: bundle, locale: english)
            .map(\.kind) == [.changes, .noTerminal])
        // The hint is the collapsed tile's only description (no tooltip, report R1), so it names the bell too.
        #expect(lines(item(bell: true)) == ["No uncommitted changes", "No terminal running", "Terminal bell rang"])
        #expect(ProjectRailAccessibility.popoverLines(for: item(bell: true), bundle: bundle, locale: english)
            .last?.kind == .bellRang)
    }
}
