import Foundation
@testable import Kite
import Testing

/// `ToolWindow`: its sidebar segment, its keymap action and its View > Tool Windows title in English and Vietnamese.
struct ToolWindowTests {
    @Test func sidebarToolWindowsAreTheSegmentsAndTheTerminalIsNot() {
        for tab in SidebarTab.allCases {
            #expect(ToolWindow(sidebarTab: tab).sidebarTab == tab)
        }
        #expect(ToolWindow.terminal.sidebarTab == nil)
        #expect(ToolWindow.allCases.compactMap(\.sidebarTab) == SidebarTab.allCases)
    }

    @Test func eachToolWindowHasItsKeymapAction() {
        #expect(ToolWindow.allCases.map(\.shortcutAction) == [
            .showFilesToolWindow, .showChangesToolWindow, .showSearchToolWindow, .showTerminalToolWindow,
        ])
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ToolWindow.allCases.map { $0.title(bundle: english) } == ["Files", "Changes", "Search", "Terminal"])
        #expect(ToolWindow.allCases.map { $0.title(bundle: vietnamese) } == ["Tệp", "Thay đổi", "Tìm kiếm", "Terminal"])
        #expect(String(localized: "menu.view.toolWindows", table: "Workspace", bundle: vietnamese) == "Cửa sổ công cụ")
        #expect(String(localized: "menu.view.toolWindows", table: "Workspace", bundle: english) == "Tool Windows")
    }
}
