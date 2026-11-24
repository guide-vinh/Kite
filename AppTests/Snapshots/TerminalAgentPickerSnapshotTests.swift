import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for step 50 A2 and A3, Kite Sky, light and dark, Small and Extra Large:
/// - `agent-strip-<size>`: the header with the sparkle and its chevron, and pills in each agent state: a shell, Claude
///   idle, Claude working (indeterminate ring, pinned), Codex working at 40 %, a shell program working, Claude needing
///   you, a shell needing you (a bell) — in two strips so every pill keeps its natural width;
/// - `agent-rail-<size>`: the project rail with a tile whose terminal needs you, one running Codex, one plain;
/// - `agent-general-<size>-<language>`: Settings → General scrolled to its end, AI Session group with Codex as the
///   default (no command field, f1) and the AI agents group; `agent-general-custom-…` with Custom (the field shows).
/// The open menu cannot be drawn here: AppKit shows it in an `NSPopupMenuWindow` that does not draw into a bitmap,
/// and capturing it from the window server needs ScreenCaptureKit; `TerminalAgentPickerHostedTests` checks its items
/// as AppKit shows them. Fakes only.
@MainActor
struct TerminalAgentPickerSnapshotTests {
    private static let sizes: [UITextSize] = [.small, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    private static let rowGap: CGFloat = 12
    private static let stripWidth: CGFloat = 900
    private static let railSize = NSSize(width: 620, height: 300)
    private static let approve = TerminalAgentSignal.attention(TerminalAgentMessage(title: nil, body: "Approve?"))

    /// A strip of `titles`, the first selected; `configure` sets each tab's state (the others are not in view).
    private func strip(
        _ titles: [String],
        configure: (TerminalTabsViewModel, [FakeTerminalSession]) -> Void
    ) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        let sessions = titles.map { FakeTerminalSession(title: $0) }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(titles.count, in: terminal)
        terminal.bellReduceMotion = { true }
        configure(terminal, sessions)
        return terminal
    }

    private func busy(
        _ terminal: TerminalTabsViewModel, _ index: Int, _ names: [String], codex: Bool = false
    ) -> TerminalBusyTab {
        let tab = terminal.tabs[index]
        return TerminalBusyTab(
            tabID: tab.id, title: tab.title, processNames: names, includesClaude: !codex && names == ["claude"],
            includesCodex: codex
        )
    }

    private func strips() async -> [TerminalTabsViewModel] {
        let first = await strip(["zsh", "claude", "claude — working", "codex — 40%"]) { terminal, sessions in
            terminal.noteForegroundActivity([
                busy(terminal, 1, ["claude"]), busy(terminal, 2, ["claude"]), busy(terminal, 3, ["codex"], codex: true),
            ])
            sessions[2].simulateAgentSignal(.progress(.indeterminate))
            sessions[3].simulateAgentSignal(.progress(.set(percent: 40)))
        }
        let second = await strip(["zsh", "make — working", "claude — needs you", "zsh — bell"]) { terminal, sessions in
            terminal.noteForegroundActivity([busy(terminal, 1, ["make"]), busy(terminal, 2, ["claude"])])
            sessions[1].simulateAgentSignal(.progress(.indeterminate))
            sessions[2].simulateAgentSignal(Self.approve)
            sessions[3].simulateBell()
        }
        return [first, second]
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func stripMarks() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let rows = await strips()
                let content = VStack(spacing: Self.rowGap) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        TerminalTabBarView(viewModel: row)
                    }
                }
                .padding(.vertical, Self.rowGap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
                .appTheme(TextSizeSnapshotTests.theme(size))
                .environment(\.motionClock, BranchSnapshotWindow.motionClock)
                .environment(\.controlActiveState, .key) // Render windows are not key: the marks would be dimmed.
                let height = CGFloat(rows.count) * (size.scale.length(Layout.terminalHeaderHeight) + Self.rowGap)
                    + Self.rowGap
                let window = SnapshotRenderer.window(
                    with: content, appearance: appearance, size: NSSize(width: Self.stripWidth, height: height)
                )
                try await SnapshotRenderer.render(
                    window, name: "agent-strip-\(size.rawValue)", appearance: appearanceName, in: directory
                )
                rows.forEach { $0.terminateAll() }
                window.close()
            }
        }
    }

    /// The rail's tiles: one needs you, one runs Codex, one plain; expanded so the hint glyphs show too.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func railNeedsYou() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let urls = ["harbor", "meadow", "lantern"].map { URL(filePath: "/projects/\($0)", directoryHint: .isDirectory) }
        let items = [
            ProjectRailItem(
                url: urls[0], snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 0, needsAttention: true),
                terminal: ProjectTerminalStatus(isTerminalRunning: true, claude: .running), foregroundProcess: "claude"
            ),
            ProjectRailItem(
                url: urls[1], snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 2),
                terminal: ProjectTerminalStatus(isTerminalRunning: true, claude: .running, agent: .codex),
                foregroundProcess: "codex"
            ),
            ProjectRailItem(
                url: urls[2], snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 0), terminal: .idle
            ),
        ]
        let palette = Palette(theme: AppSettings.appTheme.defaultValue)
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let content = HStack(alignment: .top, spacing: Layout.spacingXXLarge.base) {
                    VStack(spacing: size.scale.length(Layout.projectRailTileGap)) {
                        ForEach(items) { item in
                            ProjectRailTileContent(
                                item: item, isCurrent: false, isHovered: false, isPressed: false, isFocused: false
                            )
                        }
                    }
                    VStack(spacing: size.scale.length(Layout.projectRailRowGap)) {
                        ForEach(items) { item in
                            ProjectRailRowContent(
                                item: item, isCurrent: false, isHovered: false, isPressed: false, isFocused: false
                            )
                        }
                    }
                }
                .padding(Layout.spacingLarge.base)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(ShellGlassBackground().environment(\.usesTransparency, false))
                .appTheme(TextSizeSnapshotTests.theme(size))
                .tint(palette.accent)
                let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.railSize)
                try await SnapshotRenderer.render(
                    window, name: "agent-rail-\(size.rawValue)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalAgentPickerSnapshotTests.self)
            .languages(TerminalAgentPickerSnapshotTests.languages),
        [AIAgentChoice.codex, .custom] // A state, not a variant: both agents in every matrix.
    )
    func generalGroup(language: String, agent: AIAgentChoice) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let prefix = agent == .custom ? "agent-general-custom" : "agent-general"
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let store = FakeSettingsStore()
                store.set(agent, for: AppSettings.aiDefaultAgent)
                store.set("kite-agent --resume", for: AppSettings.aiSessionCommand)
                let settings = TextSizeSnapshotTests.theme(size, store: store)
                let view = SettingsView(
                    general: GeneralSettingsViewModel(store: store),
                    terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                    keymap: KeymapSettingsViewModel(store: store),
                    navigation: SettingsNavigationViewModel(selectedTab: .general)
                )
                .appTheme(settings)
                .environment(TerminalEngineSettingsViewModel(store: store))
                .environment(TerminalBehaviorSettingsViewModel(store: store)) // As the Settings scene: AI agents.
                .environment(TerminalNotificationSettingsViewModel(
                    store: store, poster: FakeLocalNotificationPoster(status: .authorized),
                    opener: FakeExternalURLOpener()
                ))
                .environment(\.locale, Locale(identifier: language))
                let scale = size.scale
                let contentSize = NSSize(
                    width: scale.length(Layout.settingsWindowWidth),
                    height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
                )
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
                try await scrollToTheEnd(of: window) // The AI Session group is at the pane's end.
                try await SnapshotRenderer.render(
                    window, name: "\(prefix)-\(size.rawValue)-\(language)", appearance: appearanceName,
                    in: directory
                )
                window.close()
            }
        }
    }

    /// Scrolls the Settings pane to its last row.
    private func scrollToTheEnd(of window: NSWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let scrollView = try #require(FirstClickProbe.view(of: NSScrollView.self, under: window.contentView) {
            ($0.documentView?.bounds.height ?? 0) > 0
        })
        let document = try #require(scrollView.documentView)
        let visible = scrollView.documentVisibleRect
        let end = document.isFlipped ? max(0, document.bounds.height - visible.height) : 0
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: end))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }
}
