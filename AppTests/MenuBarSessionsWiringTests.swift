import AppKit
import CoreKit
import Foundation
@testable import Kite
import ProcessKit
import SwiftUI
import Testing

/// Step 51: the composition root's menu bar wiring under tests. The controller runs, but its host is inert, so the
/// hosted test app never puts an icon in the developer's menu bar; the setting goes through the one view model.
@MainActor
struct MenuBarSessionsWiringTests {
    /// The Settings table keys of the menu bar switch (`SettingsLocalizationTests` checks the whole table).
    nonisolated static let localizationKeys: Set<String> = [
        "settings.general.aiAgents.menuBar",
        "settings.general.aiAgents.menuBar.note",
        "settings.general.aiAgents.menuBarUsage",
        "settings.general.aiAgents.menuBarUsage.note",
    ]

    private let underTest = [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]

    @Test func underTestNoStatusItemIsCreated() {
        let environment = AppEnvironment(processEnvironment: underTest)
        environment.menuBar.start()
        #expect(environment.menuBar.viewModel.isShown, "on by default")
        #expect(!environment.menuBar.isItemInstalled)
        environment.menuBar.togglePanel()
        #expect(!environment.menuBar.isItemInstalled)
    }

    @Test func theSettingIsTheViewModelsOneValue() {
        let environment = AppEnvironment(processEnvironment: underTest)
        environment.menuBar.viewModel.isShown = false
        #expect(!environment.settingsStore.value(for: AppSettings.menuBarShowsSessions))
        #expect(environment.menuBar.viewModel.snapshot.isEmpty, "no project open")
    }

    /// Step 52: the registry gets the facts feed, wanted while the icon is shown; under tests its reader is the
    /// explicit "none" reader, which knows nothing, so no test reads the developer's own AI tool files.
    @Test func theFactsFeedFollowsTheSetting() async throws {
        let environment = AppEnvironment(processEnvironment: underTest)
        let feed = try #require(environment.workspaces.agentFacts)
        #expect(feed.isWanted())
        environment.menuBar.viewModel.isShown = false
        #expect(!feed.isWanted())
        #expect(feed.reader is NoAgentSessionFactsReader)
        let process = AgentProcessIdentity(pid: 1, startedAt: Date(), kind: .claude)
        #expect(await feed.reader.facts(for: process, workingDirectory: nil) == nil)
    }

    /// FR-TERM-89, CHATVIEW: outside tests the app reads the AI tools' own files with ProcessKit's reader and Claude
    /// session locator. Building them reads nothing (the config folders are asked at the first read), so this test
    /// touches no file.
    @Test func theAppGetsTheRealReadersAndTestsTheNoneReaders() async {
        let loader = ShellEnvironmentLoader(provider: FakeShellEnvironmentProvider())
        let logger = LoggerFactory(subsystem: Self.subsystem).logger(for: .processKit)
        let store = InMemorySettingsStore(logger: LoggerFactory(subsystem: Self.subsystem).logger(for: .app))
        let app = AppEnvironment.agentSessionReaders(isUnderTest: false, loader: loader, store: store, logger: logger)
        let tests = AppEnvironment.agentSessionReaders(isUnderTest: true, loader: loader, store: store, logger: logger)
        #expect(app.facts is AgentSessionFactsReader)
        #expect(app.locator is ClaudeSessionLocator)
        #expect(tests.facts is NoAgentSessionFactsReader)
        #expect(tests.locator is NoClaudeSessionLocator)
        let process = AgentProcessIdentity(pid: 1, startedAt: Date(), kind: .claude)
        #expect(await tests.locator.locate(process) == .notFound(foldersSearched: []))
    }

    /// CHATVIEW: the Settings override reaches the locator only as an absolute folder; nothing is set by default.
    @Test func theConfigFolderOverrideIsAnAbsoluteFolderOrNothing() {
        let store = InMemorySettingsStore(logger: LoggerFactory(subsystem: Self.subsystem).logger(for: .app))
        #expect(AppEnvironment.claudeConfigFolderOverride(store) == nil)
        store.set("/Volumes/Invented/claude-config", for: AppSettings.claudeConfigFolderOverride)
        #expect(AppEnvironment.claudeConfigFolderOverride(store)?.lastPathComponent == "claude-config")
        store.set("relative/claude-config", for: AppSettings.claudeConfigFolderOverride)
        #expect(AppEnvironment.claudeConfigFolderOverride(store) == nil)
    }

    private static let subsystem = "MenuBarSessionsWiringTests"

    /// Template images (they follow the menu bar's tint, light and dark) of the menu bar's size.
    @Test(arguments: ImageAssetName.allCases)
    func theIconsAreTemplateImages(_ name: ImageAssetName) throws {
        let image = try #require(NSImage(named: name.rawValue))
        #expect(image.isTemplate)
        #expect(image.size == NSSize(width: Self.iconSide, height: Self.iconSide))
    }

    private static let iconSide: CGFloat = 18

    @Test func thePanelTakesTheKeyboardWithoutActivating() throws {
        let panel = MenuBarSessionsPanel()
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(!panel.becomesKeyOnlyIfNeeded)
        var cancels = 0
        panel.onCancel = { cancels += 1 }
        panel.cancelOperation(nil)
        #expect(cancels == 1)
        let escape = String(KeyEquivalent.escape.character)
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
            context: nil, characters: escape, charactersIgnoringModifiers: escape, isARepeat: false, keyCode: 0
        ))
        panel.sendEvent(event)
        #expect(cancels == 2, "Esc closes it whatever holds the keyboard")
    }
}
