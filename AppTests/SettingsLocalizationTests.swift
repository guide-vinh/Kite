import Foundation
@testable import Kite
import Testing

/// The `Settings` table: every key has an English and a Vietnamese value, and the format strings keep their argument.
struct SettingsLocalizationTests {
    private static let keys: Set<String> = [
        "settings.tab.general", "settings.tab.appearance", "settings.tab.terminal",
        "settings.general.fileTree", "settings.general.showHidden", "settings.general.respectGitignore",
        "settings.general.fileTree.note", "settings.general.editor", "settings.general.usesPreviewTab",
        "settings.general.usesPreviewTab.note",
        "settings.appearance.mode", "settings.appearance.mode.system", "settings.appearance.mode.light",
        "settings.appearance.mode.dark", "settings.appearance.theme", "settings.appearance.theme.card %@",
        "settings.appearance.editorSize", "settings.appearance.transparency", "settings.appearance.transparency.hint",
        "settings.appearance.pathBar", "settings.appearance.pathBar.hint",
        "settings.appearance.group.window", "settings.appearance.group.text", "settings.appearance.mode.hint",
        "settings.terminal.group.font",
        "settings.appearance.sidebarSize", "settings.appearance.sidebarSize.small",
        "settings.appearance.sidebarSize.medium", "settings.appearance.sidebarSize.large",
        "settings.terminal.theme", "settings.terminal.theme.matchApp", "settings.terminal.font",
        "settings.terminal.font.system", "settings.terminal.size", "settings.terminal.size.value %@",
        "settings.terminal.preview", "settings.terminal.preview.accessibility",
    ]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Settings",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test(arguments: ["en", "vi"])
    func everyKeyHasANonEmptyValue(language: String) throws {
        let table = try table(for: language)
        #expect(Set(table.keys) == Self.keys.union(TerminalEngineSettingsLocalizationTests.keys))
        for (key, value) in table {
            #expect(!value.isEmpty, "\(language) \(key)")
            #expect(value != key, "\(language) \(key)")
        }
    }

    @Test(arguments: ["en", "vi"])
    func formatStringsKeepTheirArgument(language: String) throws {
        let table = try table(for: language)
        for key in Self.keys where key.hasSuffix("%@") {
            #expect(table[key]?.contains("%@") == true, "\(language) \(key)")
        }
    }

    @Test func vietnameseLabelsAreTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        // Identical by design: the loanword "Terminal" and the unit "%@ pt".
        let sameInBoth: Set = ["settings.tab.terminal", "settings.terminal.size.value %@"]
        for key in Self.keys.subtracting(sameInBoth) {
            #expect(english[key] != vietnamese[key], "\(key)")
        }
    }

    @Test func appearanceOptionsAndCardLabelReadTheTable() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let card = String(
            format: bundle.localizedString(forKey: "settings.appearance.theme.card %@", value: nil, table: "Settings"),
            "Giấy"
        )
        #expect(card == "Chủ đề Giấy")
        let english = try LocalizationBundle.bundle(for: "en")
        let titles = ["system", "light", "dark"].map {
            english.localizedString(forKey: "settings.appearance.mode.\($0)", value: nil, table: "Settings")
        }
        #expect(titles == ["System", "Light", "Dark"])
    }
}
