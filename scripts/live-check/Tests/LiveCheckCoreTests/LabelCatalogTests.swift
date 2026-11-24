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
        let data = try Data(contentsOf: resources.appendingPathComponent("\(table).xcstrings"))
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(root["strings"] as? [String: Any])
        let entry = strings[key] as? [String: Any]
        let localizations = entry?["localizations"] as? [String: Any]
        let unit = (localizations?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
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

    @Test func branchLineLabel() throws {
        let format = try #require(try Self.english("branchAccessory.accessibility.branch", table: "Workspace"))
        #expect(format.replacingOccurrences(of: "%@", with: "main") == EditorBranchLabel.spokenBranch("main"))
    }
}
