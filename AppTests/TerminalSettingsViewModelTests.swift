import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings > Terminal: every control writes the shared settings model (and through it the store), the font list comes
/// from the injected lister, the size is clamped, and "Match app theme" follows the app theme.
@MainActor
struct TerminalSettingsViewModelTests {
    private let store = FakeSettingsStore()
    private let lister = FakeMonospacedFontLister()

    private func makeViewModel() -> TerminalSettingsViewModel {
        TerminalSettingsViewModel(
            appearance: AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier()),
            fontLister: lister
        )
    }

    @Test func fontOptionsAreTheSystemFontThenTheListersFamilies() {
        let viewModel = makeViewModel()
        #expect(viewModel.fontOptions == [.systemMonospaced])
        viewModel.loadFonts()
        viewModel.loadFonts()
        #expect(lister.calls == 1)
        #expect(viewModel.fontOptions.map(\.fontName) == [nil, "Menlo-Regular", "Monaco"])
        #expect(viewModel.fontOptions.map(\.familyName) == [nil, "Menlo", "Monaco"])
    }

    @Test func aStoredFontThatIsNotListedStaysSelectable() {
        store.set("Removed-Font", for: AppSettings.terminalFontName)
        let viewModel = makeViewModel()
        viewModel.loadFonts()
        #expect(viewModel.fontOptions.map(\.fontName) == [nil, "Menlo-Regular", "Monaco", "Removed-Font"])
        #expect(viewModel.fontName == "Removed-Font")
    }

    @Test func choosingAFontWritesTheModelAndTheStore() {
        let viewModel = makeViewModel()
        viewModel.fontName = "Monaco"
        #expect(viewModel.appearance.terminalFontName == "Monaco")
        #expect(store.value(for: AppSettings.terminalFontName) == "Monaco")
        #expect(viewModel.previewFontName == "Monaco")
        viewModel.fontName = nil
        #expect(store.value(for: AppSettings.terminalFontName) == nil)
        let systemFont = TerminalConfigurationFactory.systemMonospacedFontName(size: viewModel.fontSize)
        #expect(viewModel.previewFontName == systemFont)
    }

    @Test func fontSizeIsClampedToTheSettingsLimits() {
        let viewModel = makeViewModel()
        #expect(viewModel.fontSizeRange == Limits.minTerminalFontSize ... Limits.maxTerminalFontSize)
        viewModel.fontSize = Limits.maxTerminalFontSize + Limits.terminalFontSizeStep
        #expect(viewModel.fontSize == Limits.maxTerminalFontSize)
        #expect(store.value(for: AppSettings.terminalFontSize) == Limits.maxTerminalFontSize)
        viewModel.fontSize = Limits.minTerminalFontSize - Limits.terminalFontSizeStep
        #expect(viewModel.fontSize == Limits.minTerminalFontSize)
        viewModel.fontSize = 14.5
        #expect(store.value(for: AppSettings.terminalFontSize) == 14.5)
    }

    @Test func fontSizeTextUsesTheLocaleAndAtMostOneDecimal() {
        let viewModel = makeViewModel()
        viewModel.fontSize = 12.5
        #expect(viewModel.fontSizeText(locale: Locale(identifier: "en")) == "12.5")
        #expect(viewModel.fontSizeText(locale: Locale(identifier: "vi")) == "12,5")
        viewModel.fontSize = 13
        #expect(viewModel.fontSizeText(locale: Locale(identifier: "en")) == "13")
    }

    @Test func matchAppThemeFollowsTheAppThemeAndASpecificThemeWins() {
        let viewModel = makeViewModel()
        #expect(viewModel.themeChoice == .matchAppTheme)
        viewModel.appearance.appTheme = .fern
        #expect(viewModel.previewTheme == .fern)
        viewModel.themeChoice = .theme(.dusk)
        #expect(viewModel.appearance.terminalTheme == .theme(.dusk))
        #expect(store.value(for: AppSettings.terminalTheme) == .theme(.dusk))
        #expect(viewModel.previewTheme == .dusk)
        viewModel.appearance.appTheme = .paper
        #expect(viewModel.previewTheme == .dusk)
        viewModel.themeChoice = .matchAppTheme
        #expect(viewModel.previewTheme == .paper)
    }

    @Test func pickerListsMatchAppThemeFirstThenEveryTheme() {
        #expect(TerminalThemeChoice.allChoices.first == .matchAppTheme)
        #expect(Array(TerminalThemeChoice.allChoices.dropFirst()) == ThemeID.allCases.map(TerminalThemeChoice.theme))
    }
}
