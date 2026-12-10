import Foundation
@testable import Kite
import Testing

/// AUDIT3 ST17: Search Everywhere's Settings tab finds every switch, stepper and segmented control of the Settings
/// window, each in its own tab, with its title and keywords translated in English and Vietnamese.
@MainActor
struct SettingsCatalogCompletenessTests {
    /// The controls the catalog lacked before ST17, by the tab that shows them.
    private static let addedControls: [SettingsControl: SettingsTab] = [
        .restoresTerminalOutput: .general, .showsProjectIcons: .general, .shellIntegration: .general,
        .commandHistory: .general, .defaultAgent: .general, .namesClaudeSessions: .general,
        .resumesAgentsAfterUpdate: .general, .notifiesInBackground: .general, .longCommandNotification: .general,
        .menuBarSessions: .general, .menuBarUsage: .general, .chatLayout: .general, .checksForUpdates: .general,
        .editorTabWidth: .editor,
        .usesTransparency: .appearance, .showsPathBar: .appearance, .optionAsMeta: .shell, .scrollbackLines: .shell,
        .scrollsToBottomOnInput: .shell, .terminalOpensFolderPathsOnClick: .shell,
    ]

    @Test func theControlsMissingBeforeAreInTheirTabs() {
        for (control, tab) in Self.addedControls {
            #expect(SettingsControl.allCases.contains(control), "\(control)")
            #expect(control.tab == tab, "\(control)")
        }
        #expect(SettingsControl.allCases.filter { $0.tab == .shell }.count == 9)
    }

    @Test(arguments: ["en", "vi"])
    func everyControlHasATranslatedTitleAndKeywords(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        var titles: Set<String> = []
        for control in SettingsControl.allCases {
            let title = control.title(bundle: bundle, locale: locale)
            #expect(!title.isEmpty && !title.hasPrefix("settings."), "\(control) \(language): \(title)")
            #expect(titles.insert("\(control.tab) \(title)").inserted, "\(control) \(language): a second \(title)")
            let keywords = control.keywords(bundle: bundle, locale: locale)
            #expect(!keywords.contains("searchEverywhere."), "\(control) \(language): \(keywords)")
        }
    }

    @Test func aQueryForAnAddedControlFindsIt() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        let candidates = SettingsControl.allCases.map { control in
            SearchEverywhereRanking.SettingsCandidate(
                control: control, title: control.title(bundle: bundle, locale: locale),
                tabTitle: control.tab.title(bundle: bundle, locale: locale),
                keywords: control.keywords(bundle: bundle, locale: locale)
            )
        }
        let tabWidth = SearchEverywhereRanking.settings(candidates, query: "tab width")
        #expect(tabWidth.first.map(Self.control(of:)) == .editorTabWidth)
        let meta = SearchEverywhereRanking.settings(candidates, query: "option as meta")
        #expect(meta.first.map(Self.control(of:)) == .optionAsMeta)
    }

    private static func control(of item: SearchEverywhereItem) -> SettingsControl? {
        guard case let .setting(control, _, _, _) = item else {
            return nil
        }
        return control
    }
}
