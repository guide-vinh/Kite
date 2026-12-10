import Foundation
@testable import Kite
import Testing

/// Send to Coordinator…'s disabled reason in the context menus (G9): the line under the item is short enough that the
/// menu keeps a normal width (a long line made the terminal tab's menu screen-wide, cut in the middle), in English and
/// Vietnamese; the full reason stays as the item's help.
struct HubHandoffUnavailableReasonTests {
    @Test(arguments: HubHandoffUnavailableReason.allCases, ["en", "vi"])
    func theMenuLineIsShortAndTranslated(reason: HubHandoffUnavailableReason, language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let line = reason.menuLine(bundle: bundle)
        let full = reason.text(bundle: bundle)
        #expect(!line.hasPrefix("terminal."), "the key came back: the string is missing")
        #expect(!full.hasPrefix("terminal."), "the key came back: the string is missing")
        #expect(line.count <= Limits.handoffMenuLineMaxCharacters, "\(line.count) characters: \(line)")
        #expect(full.count >= line.count)
    }

    @Test(arguments: HubHandoffUnavailableReason.allCases)
    func eachReasonHasItsOwnLine(reason: HubHandoffUnavailableReason) throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let others = HubHandoffUnavailableReason.allCases.filter { $0 != reason }
        #expect(others.allSatisfy { $0.menuLine(bundle: bundle) != reason.menuLine(bundle: bundle) })
    }

    @Test func theNoHubLineNamesWhereToSetIt() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(HubHandoffUnavailableReason.noHubFolder.menuLine(bundle: english)
            == "Set the coordinator folder in Settings → General first.")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(HubHandoffUnavailableReason.noHubFolder.menuLine(bundle: vietnamese).contains("Cài đặt → Chung"))
    }
}
