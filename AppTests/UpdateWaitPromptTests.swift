import Foundation
@testable import Kite
import Testing

/// UPDATEWAIT: the update-relaunch question's text in English and Vietnamese (count in the title, the app's name and
/// the busy tabs in the message), and the prompter's answers.
@MainActor
struct UpdateWaitPromptTests {
    private static let english = Locale(identifier: "en")
    private static let vietnamese = Locale(identifier: "vi")
    private static let appName = "Kite"

    private static func tab(_ title: String, _ names: [String], project: String) -> TerminalBusyTab {
        TerminalBusyTab(tabID: UUID(), title: title, processNames: names, projectName: project)
    }

    @Test func englishTitleCountsTheTerminals() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let one = UpdateWaitPrompt(appName: Self.appName, entries: [Self.tab("gate", ["bash"], project: "alpha")])
        let two = UpdateWaitPrompt(appName: Self.appName, entries: one.entries + one.entries)
        #expect(one.title(bundle: bundle, locale: Self.english) == "1 terminal is still running a command")
        #expect(two.title(bundle: bundle, locale: Self.english) == "2 terminals are still running commands")
    }

    @Test func englishMessageNamesTheBusyTabs() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let prompt = UpdateWaitPrompt(appName: Self.appName, entries: [
            Self.tab("gate", ["claude"], project: "alpha"), Self.tab("zsh", ["sleep"], project: "beta"),
        ])
        #expect(prompt.message(bundle: bundle, locale: Self.english) == """
        Kite restarts to update and these commands will stop.

        alpha — gate: claude
        beta — zsh: sleep
        """)
    }

    @Test func vietnameseIsTranslated() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let prompt = UpdateWaitPrompt(appName: Self.appName, entries: [Self.tab("gate", ["bash"], project: "alpha")])
        #expect(prompt.title(bundle: bundle, locale: Self.vietnamese) == "1 terminal vẫn đang chạy lệnh")
        #expect(prompt.message(bundle: bundle, locale: Self.vietnamese).hasPrefix(
            "Kite sẽ khởi động lại để cập nhật và các lệnh này sẽ dừng."
        ))
    }

    @Test func theButtonsAreLocalized() throws {
        for (language, expected) in [
            ("en", ["Update When They Finish", "Update Now", "Later"]),
            ("vi", ["Cập nhật khi chạy xong", "Cập nhật ngay", "Để sau"]),
        ] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let locale = Locale(identifier: language)
            let titles = ["update.wait.whenTheyFinish", "update.wait.now", "update.wait.later"].map {
                String(localized: String.LocalizationValue($0), table: "Terminal", bundle: bundle, locale: locale)
            }
            #expect(titles == expected)
        }
    }

    @Test func theAnswerReachesTheAskerAndADismissalIsLater() async {
        let prompter = UpdateWaitPrompter()
        let prompt = UpdateWaitPrompt(appName: Self.appName, entries: [])
        let asked = Task { await prompter.ask(prompt) }
        #expect(await Poll.until { prompter.prompt != nil })
        prompter.answer(.now)
        #expect(await asked.value == .now)
        let dismissed = Task { await prompter.ask(prompt) }
        #expect(await Poll.until { prompter.prompt != nil })
        prompter.dismissed(prompter.prompt?.id)
        #expect(await dismissed.value == .later)
        #expect(prompter.prompt == nil)
    }
}
