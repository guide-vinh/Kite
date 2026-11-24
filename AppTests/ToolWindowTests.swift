import Foundation
@testable import Kite
import Testing

/// `ToolWindow`: its sidebar segment, its keymap action and its View > Tool Windows title in English and Vietnamese;
/// the Search item of that submenu (no tool window since step 25 round C2: it opens the Find in Files popup).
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
            .showFilesToolWindow, .showChangesToolWindow, .showRunToolWindow, .showSessionsToolWindow,
            .showTerminalToolWindow,
        ])
        // Step 47 added Run (PO-approved); Search stays a popup.
        // G3 phase 1 prototype (form A): Sessions.
        #expect(SidebarTab.allCases == [.files, .changes, .run, .sessions], "Search is no sidebar segment any more")
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ToolWindow.allCases.map { $0.title(bundle: english) } == [
            "Files",
            "Changes",
            "Run",
            "Sessions",
            "Terminal",
        ])
        #expect(ToolWindow.allCases.map { $0.title(bundle: vietnamese) } == [
            "Tệp",
            "Thay đổi",
            "Chạy",
            "Phiên",
            "Terminal",
        ])
        #expect(ToolWindowCommands.searchTitle(bundle: english) == "Search")
        #expect(ToolWindowCommands.searchTitle(bundle: vietnamese) == "Tìm kiếm")
        #expect(String(localized: "menu.view.toolWindows", table: "Workspace", bundle: vietnamese) == "Cửa sổ công cụ")
        #expect(String(localized: "menu.view.toolWindows", table: "Workspace", bundle: english) == "Tool Windows")
    }
}
