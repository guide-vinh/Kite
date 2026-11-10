import Foundation
@testable import Kite
import Testing

/// The Terminate / Cancel question's text in English and Vietnamese: titles per scope, process names as data.
struct TerminalTerminationPromptTests {
    private static let english = Locale(identifier: "en")
    private static let vietnamese = Locale(identifier: "vi")

    private static func tab(_ title: String, _ names: [String], project: String? = nil) -> TerminalBusyTab {
        TerminalBusyTab(tabID: UUID(), title: title, processNames: names, projectName: project)
    }

    @Test func englishTitlesFollowTheScope() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let entries = [Self.tab("zsh", ["claude"])]
        let titles = [TerminalTerminationPrompt.Scope.tab, .window, .project, .quit].map {
            TerminalTerminationPrompt(scope: $0, entries: entries).title(bundle: bundle, locale: Self.english)
        }
        #expect(titles == [
            "Do you want to terminate running processes in this tab?",
            "Do you want to terminate running processes in this window?",
            "Do you want to terminate running processes in this project?",
            "Do you want to terminate running processes in all windows?",
        ])
    }

    @Test func vietnameseTitlesAreTranslated() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let entries = [Self.tab("zsh", ["claude"])]
        let titles = [TerminalTerminationPrompt.Scope.tab, .window, .project, .quit].map {
            TerminalTerminationPrompt(scope: $0, entries: entries).title(bundle: bundle, locale: Self.vietnamese)
        }
        #expect(titles == [
            "Bạn có muốn kết thúc các tiến trình đang chạy trong tab này không?",
            "Bạn có muốn kết thúc các tiến trình đang chạy trong cửa sổ này không?",
            "Bạn có muốn kết thúc các tiến trình đang chạy trong dự án này không?",
            "Bạn có muốn kết thúc các tiến trình đang chạy trong tất cả cửa sổ không?",
        ])
    }

    @Test func tabMessageListsTheProcessNames() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let prompt = TerminalTerminationPrompt(scope: .tab, entries: [Self.tab("zsh", ["claude", "node"])])
        #expect(prompt.message(bundle: bundle, locale: Self.english) == "claude, node")
    }

    @Test func windowMessageHasOneLinePerBusyTab() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let prompt = TerminalTerminationPrompt(
            scope: .window,
            entries: [Self.tab("zsh", ["claude", "node"]), Self.tab("build", ["npm"])]
        )
        #expect(prompt.message(bundle: bundle, locale: Self.english) == "zsh: claude, node\nbuild: npm")
    }

    @Test func quitMessagePrefixesTheProject() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let prompt = TerminalTerminationPrompt(
            scope: .quit,
            entries: [Self.tab("zsh", ["claude"], project: "Kite"), Self.tab("zsh", ["node"], project: "Web")]
        )
        #expect(prompt.message(bundle: bundle, locale: Self.english) == "Kite — zsh: claude\nWeb — zsh: node")
    }

    @Test func unnamedProcessesUseALocalizedPhrase() throws {
        let english = TerminalTerminationPrompt(scope: .tab, entries: [Self.tab("zsh", [])])
        #expect(try english.message(bundle: LocalizationBundle.bundle(for: "en"), locale: Self.english)
            == "a running process")
        let vietnamese = TerminalTerminationPrompt(scope: .window, entries: [Self.tab("zsh", [])])
        #expect(try vietnamese.message(bundle: LocalizationBundle.bundle(for: "vi"), locale: Self.vietnamese)
            == "zsh: một tiến trình đang chạy")
    }

    @Test func namesAreDataNotLocalizationKeys() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let prompt = TerminalTerminationPrompt(scope: .tab, entries: [Self.tab("zsh", ["terminal.restart"])])
        #expect(prompt.message(bundle: bundle, locale: Self.english) == "terminal.restart")
    }
}
