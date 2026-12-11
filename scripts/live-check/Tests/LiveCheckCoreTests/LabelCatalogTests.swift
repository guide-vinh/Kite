import Foundation
import LiveCheckCore
import Testing

/// The labels LC2 Peer 6 brought up to today's UI, held against the app's own string catalogs (English), so a later
/// rename fails here instead of as a timeout in the live run. Reads only files of this repository.
@Suite("Labels against the app's string catalogs")
struct LabelCatalogTests {
    /// `<repo>/App/Resources`, found from this file's place (`scripts/live-check/Tests/LiveCheckCoreTests`).
    private static let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("App/Resources")

    private static func english(_ key: String, table: String) throws -> String? {
        try localized(key, table: table, language: "en")
    }

    private static func localized(_ key: String, table: String, language: String) throws -> String? {
        let data = try Data(contentsOf: resources.appendingPathComponent("\(table).xcstrings"))
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(root["strings"] as? [String: Any])
        let entry = strings[key] as? [String: Any]
        let localizations = entry?["localizations"] as? [String: Any]
        let unit = (localizations?[language] as? [String: Any])?["stringUnit"] as? [String: Any]
        return unit?["value"] as? String
    }

    @Test func aiAgentSettings() throws {
        let field = try Self.english("settings.general.aiSession.field", table: "Settings")
        #expect(field == TerminalLabels.aiSessionField)
        #expect(try Self.english("terminal.agent.custom", table: "Terminal") == TerminalLabels.customAgent)
        #expect(try Self.english("terminal.agent.claudeCode", table: "Terminal") == TerminalLabels.claudeCodeAgent)
    }

    @Test func openProjectsInAndRail() throws {
        let current = try Self.english("settings.general.openProjectsIn.currentWindow", table: "Settings")
        #expect(current == TerminalLabels.currentWindow)
        let close = try Self.english("projectRail.action.closeProject", table: "ProjectRail")
        #expect(close == V1Labels.closeProjectAction)
        #expect(try Self.english("projectRail.accessibility.current", table: "ProjectRail") == V1Labels.currentProject)
    }

    /// CMNAME2: the editor strip read in a Vietnamese copy (crossmode h8, hosted 48717331244: "tabs: []").
    @Test func editorStripInBothLanguages() throws {
        #expect(try Self.english("editor.tabs.label", table: "Editor") == V1Labels.editorTabs)
        let vietnamese = try Self.localized("editor.tabs.label", table: "Editor", language: "vi")
        #expect(vietnamese == V1Labels.editorTabsVietnamese)
        #expect(V1Labels.editorTabsAnyLanguage == [V1Labels.editorTabs, V1Labels.editorTabsVietnamese])
    }

    @Test func branchLineLabel() throws {
        let format = try #require(try Self.english("branchAccessory.accessibility.branch", table: "Workspace"))
        #expect(format.replacingOccurrences(of: "%@", with: "main") == EditorBranchLabel.spokenBranch("main"))
    }

    /// HARNESS2: the engine switch's tab, the attention marks and the rail toggle (G, H, I, M, N, O).
    @Test func harnessTwoLabels() throws {
        #expect(try Self.english("settings.tab.shell", table: "Settings") == TerminalLabels.shellTab)
        #expect(try Self.english("terminal.tab.needsYou", table: "Terminal") == TerminalLabels.pillNeedsYou)
        #expect(try Self.english("terminal.tab.bell", table: "Terminal") == TerminalLabels.pillBell)
        #expect(try Self.english("projectRail.accessibility.needsYou", table: "ProjectRail") == V1Labels.needsYou)
        #expect(try Self.english("projectRail.accessibility.bell", table: "ProjectRail") == V1Labels.bellRang)
        #expect(try Self.english("projectRail.footer.expand", table: "ProjectRail") == V1Labels.expandRail)
        #expect(try Self.english("projectRail.footer.collapse", table: "ProjectRail") == V1Labels.collapseRail)
        let jump = try #require(try Self.english("terminal.bellJump.help", table: "Terminal"))
        #expect(jump.replacingOccurrences(of: "%@", with: "ahead") == TerminalLabels.bellJump(project: "ahead"))
    }
}
