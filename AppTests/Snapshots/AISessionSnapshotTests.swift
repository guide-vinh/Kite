import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `ai-*`) for New AI Session, Kite Sky, light and dark, Medium and Extra
/// Large: the header's button at rest and with pills near and past overflow (`ai-strip`), the panel's notice
/// (`ai-notice`, English and Vietnamese), the Settings → General group, with its error (`ai-general`), and the Keymap
/// row (`ai-keymap`). Fakes only (no shell is started).
@MainActor
struct AISessionSnapshotTests {
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    private static let tabCounts = [1, 3, 7, 14]
    private static let rowGap: CGFloat = 12
    private static let panelSize = NSSize(width: 900, height: 320)

    private func makeTerminal(tabs count: Int) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... count).map { FakeTerminalSession(title: "zsh — tab \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(count, in: terminal)
        return terminal
    }

    private func name(_ prefix: String, _ size: UITextSize, _ language: String) -> String {
        "\(prefix)-\(size.rawValue)-\(language)"
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func headerButton() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                var strips: [TerminalTabsViewModel] = []
                for count in Self.tabCounts {
                    await strips.append(makeTerminal(tabs: count))
                }
                let settings = TextSizeSnapshotTests.theme(size)
                let content = VStack(spacing: Self.rowGap) {
                    ForEach(Array(strips.enumerated()), id: \.offset) { _, strip in
                        TerminalTabBarView(viewModel: strip)
                    }
                }
                .padding(.vertical, Self.rowGap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
                .appTheme(settings)
                let height = CGFloat(Self.tabCounts.count) *
                    (size.scale.length(Layout.terminalHeaderHeight) + Self.rowGap)
                    + Self.rowGap
                let window = SnapshotRenderer.window(
                    with: content, appearance: appearance, size: NSSize(width: Self.panelSize.width, height: height)
                )
                try await SnapshotRenderer.render(
                    window, name: name("ai-strip", size, "en"), appearance: appearanceName, in: directory
                )
                strips.forEach { $0.terminateAll() }
                window.close()
            }
        }
    }

    /// `ai-strip-busy`: one header while New AI Session checks for its tool: since UX1-10 its tab is already open (four
    /// tabs) and the sparkle button stays enabled (brief 41 B3's disabled look is gone), "+" beside it.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func headerButtonWhileChecking() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let tabs = 3
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let fixture = TerminalTestFixture()
                fixture.sessionProvider.queued = (1 ... tabs + 1).map { FakeTerminalSession(title: "zsh — tab \($0)") }
                let terminal = await fixture.makeActivatedViewModel()
                await SnapshotSessions.openTabs(tabs, in: terminal)
                fixture.aiToolLocator.hold()
                let check = Task { await terminal.startAISession() }
                #expect(await waitUntil { terminal.isCheckingAITool })
                let strip = TerminalTabBarView(viewModel: terminal)
                    .padding(.vertical, Self.rowGap)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
                    .appTheme(TextSizeSnapshotTests.theme(size))
                let height = size.scale.length(Layout.terminalHeaderHeight) + 2 * Self.rowGap
                let window = SnapshotRenderer.window(
                    with: strip, appearance: appearance, size: NSSize(width: Self.panelSize.width, height: height)
                )
                try await SnapshotRenderer.render(
                    window, name: name("ai-strip-busy", size, "en"), appearance: appearanceName, in: directory
                )
                fixture.aiToolLocator.release()
                await check.value
                terminal.terminateAll()
                window.close()
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: AISessionSnapshotTests.self).languages(AISessionSnapshotTests.languages)
    )
    func noticeInThePanel(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let invalidMessage = try Self.invalidCommandMessage(language: language)
        let notices: [(String, AISessionNotice)] = [
            ("ai-notice-not-found", .toolNotFound(name: "claude")),
            ("ai-notice-invalid", .invalidCommand(message: invalidMessage)),
        ]
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for size in matrix.sizes(Self.sizes) {
            for (prefix, notice) in notices {
                for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let terminal = await makeTerminal(tabs: 2)
                    terminal.aiSessionNotice = notice
                    let panel = TerminalPanelView(viewModel: terminal)
                        .appTheme(TextSizeSnapshotTests.theme(size))
                        .environment(\.locale, Locale(identifier: language))
                    let window = SnapshotRenderer.window(with: panel, appearance: appearance, size: Self.panelSize)
                    try await SnapshotRenderer.render(
                        window, name: name(prefix, size, language), appearance: appearanceName, in: directory
                    )
                    terminal.terminateAll()
                    window.close()
                }
            }
        }
    }

    /// The app builds this message in its own language (`localizedDescription`); the render takes it from CoreKit's
    /// catalog in `language`, so the Vietnamese variant shows Vietnamese (RV-REL item 6).
    private static func invalidCommandMessage(language: String) throws -> String {
        let key = "The AI session command cannot contain line breaks, tabs or other control characters."
        let bundle = try LocalizationBundle.packageBundle("CoreKit_CoreKit", for: language)
        let message = bundle.localizedString(forKey: key, value: nil, table: "TerminalErrors")
        #expect(language == "en" || message != key, "no \(language) message for the invalid command")
        return message
    }

    private func renderSettings(
        _ tab: SettingsTab,
        named prefix: String,
        language: String,
        in directory: URL,
        scrollsToTheEnd: Bool = false,
        configure: (FakeSettingsStore, GeneralSettingsViewModel, KeymapSettingsViewModel) -> Void,
        afterShown: (GeneralSettingsViewModel) -> Void = { _ in }
    ) async throws {
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let store = FakeSettingsStore()
                let settings = TextSizeSnapshotTests.theme(size, store: store)
                let general = GeneralSettingsViewModel(store: store)
                let keymap = KeymapSettingsViewModel(store: store)
                configure(store, general, keymap)
                let view = SettingsView(
                    general: general,
                    terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                    keymap: keymap,
                    navigation: SettingsNavigationViewModel(selectedTab: tab)
                )
                .appTheme(settings)
                .environment(TerminalEngineSettingsViewModel(store: store))
                .environment(\.locale, Locale(identifier: language))
                let scale = size.scale
                let contentSize = NSSize(
                    width: scale.length(Layout.settingsWindowWidth),
                    height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
                )
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
                // The pane's `refresh()` runs when it appears and takes the field back to the stored value.
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                afterShown(general)
                if scrollsToTheEnd {
                    try await SettingsPaneScroll.toTheEnd(of: window)
                }
                try await SnapshotRenderer.render(
                    window, name: name(prefix, size, language), appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: AISessionSnapshotTests.self).languages(AISessionSnapshotTests.languages)
    )
    func generalGroup(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await renderSettings(.general, named: "ai-general", language: language, in: directory) { _, _, _ in }
        try await renderSettings(
            .general,
            named: "ai-general-empty",
            language: language,
            in: directory
        ) { store, _, _ in
            store.set("", for: AppSettings.aiSessionCommand)
        }
        // The command field shows only while Custom is the default agent, and the AI agents group, with the field's
        // error row, sits below the window's height: the render picks Custom and scrolls to the end (RV-REL item 7).
        try await renderSettings(
            .general,
            named: "ai-general-error",
            language: language,
            in: directory,
            scrollsToTheEnd: true
        ) { store, _, _ in
            store.set(AIAgentChoice.custom, for: AppSettings.aiDefaultAgent)
        } afterShown: { general in
            general.aiSessionCommand = "tool\twith-a-tab"
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: AISessionSnapshotTests.self).languages(AISessionSnapshotTests.languages)
    )
    func keymapRow(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let bundle = try LocalizationBundle.bundle(for: language)
        let title = bundle.localizedString(forKey: "terminal.newAISession", value: nil, table: "Terminal")
        try await renderSettings(.keymap, named: "ai-keymap", language: language, in: directory) { _, _, keymap in
            keymap.searchText = title
        }
    }
}
