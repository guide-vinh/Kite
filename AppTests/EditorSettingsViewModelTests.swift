import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Settings > Editor (step 44): the typed keys and their defaults, persistence, the Editor tab and its controls.
@MainActor
struct EditorSettingsViewModelTests {
    @Test func keysAndDefaults() {
        let store = FakeSettingsStore()
        #expect(AppSettings.editorShowsWhitespace.name == "editor.showsWhitespace")
        #expect(AppSettings.editorAutoClosesBrackets.name == "editor.autoClosesBrackets")
        #expect(AppSettings.editorTrimsTrailingWhitespaceOnSave.name == "editor.trimsTrailingWhitespaceOnSave")
        #expect(AppSettings.editorEnsuresFinalNewlineOnSave.name == "editor.ensuresFinalNewlineOnSave")
        #expect(store.value(for: AppSettings.editorShowsWhitespace) == false)
        #expect(store.value(for: AppSettings.editorAutoClosesBrackets) == true)
        #expect(store.value(for: AppSettings.editorTrimsTrailingWhitespaceOnSave) == false)
        #expect(store.value(for: AppSettings.editorEnsuresFinalNewlineOnSave) == false)
        let editor = EditorSettingsViewModel(store: store)
        #expect(!editor.wrapsLinesByDefault)
        #expect(!editor.showsWhitespace)
        #expect(editor.autoClosesBrackets)
        #expect(editor.saveCleanup.isEmpty)
    }

    @Test func everyChangeIsStoredAndReadBack() {
        let store = FakeSettingsStore()
        let editor = EditorSettingsViewModel(store: store)
        editor.wrapsLinesByDefault = true
        editor.showsWhitespace = true
        editor.autoClosesBrackets = false
        editor.trimsTrailingWhitespaceOnSave = true
        editor.ensuresFinalNewlineOnSave = true
        #expect(store.value(for: AppSettings.editorWrapsLines))
        #expect(store.value(for: AppSettings.editorShowsWhitespace))
        #expect(!store.value(for: AppSettings.editorAutoClosesBrackets))
        #expect(store.value(for: AppSettings.editorTrimsTrailingWhitespaceOnSave))
        #expect(store.value(for: AppSettings.editorEnsuresFinalNewlineOnSave))
        let reread = EditorSettingsViewModel(store: store)
        #expect(reread.wrapsLinesByDefault && reread.showsWhitespace && !reread.autoClosesBrackets)
        #expect(reread.saveCleanup == SaveCleanupOptions(trimsTrailingWhitespace: true, ensuresFinalNewline: true))
    }

    @Test func theSharedAppearanceModelOwnsTheEditorOptions() {
        let store = FakeSettingsStore()
        store.set(true, for: AppSettings.editorShowsWhitespace)
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(appearance.editor.showsWhitespace)
    }

    @Test func theEditorTabFollowsGeneralAndHoldsTheEditorControls() {
        #expect(SettingsTab.allCases == [.general, .editor, .appearance, .terminal, .shell, .keymap])
        let editorControls = SettingsControl.allCases.filter { $0.tab == .editor }
        #expect(editorControls == [
            .usesPreviewTab, .softWrapByDefault, .showsWhitespace, .autoClosesBrackets,
            .trimsTrailingWhitespaceOnSave, .ensuresFinalNewlineOnSave, .editorTabWidth,
        ])
        #expect(
            SettingsControl.allCases.filter { $0.tab == .general }
                == [.showHiddenFiles, .respectGitignore, .projectOpenTarget, .restoresTerminalTabs,
                    .terminalPastesImagesIntoAgents, // Step 50 X3c: the ⌘V image switch is in General's AI agents.
                    .restoresTerminalOutput, .showsProjectIcons, .shellIntegration, .commandHistory, .defaultAgent,
                    .namesClaudeSessions, .resumesAgentsAfterUpdate, .notifiesInBackground, .longCommandNotification,
                    .menuBarSessions, .menuBarUsage, .chatLayout, .checksForUpdates] // AUDIT3 ST17.
        )
    }

    @Test(arguments: ["en", "vi"])
    func theEditorTabAndItsControlsAreLocalized(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let expectedTab = language == "en" ? "Editor" : "Soạn thảo"
        #expect(SettingsTab.editor.title(bundle: bundle, locale: locale) == expectedTab)
        for control in SettingsControl.allCases where control.tab == .editor {
            let title = control.title(bundle: bundle, locale: locale)
            #expect(!title.isEmpty && !title.hasPrefix("settings."), "\(control) \(language)")
            let keywords = control.keywords(bundle: bundle, locale: locale)
            #expect(!keywords.contains("searchEverywhere."), "\(control) \(language)")
        }
    }
}
