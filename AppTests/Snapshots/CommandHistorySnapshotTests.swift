import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), brief 49 Peer 2 (FR-TERM-20/21), Small and Extra Large, English and
/// Vietnamese, light and dark:
/// - `p2-history-<state>-<size>-<en|vi>-<light|dark>.png`: the Command History card over a project window: `list`
///   (four commands, one failed, two run more than once), `filtered` ("git"), `empty`, `integrationOff`,
///   `recordingOff` (saved commands with the note) and `error` (an unreadable history);
/// - `p2-history-settings-<size>-<en|vi>-<light|dark>.png`: Settings → General with Remember terminal commands.
/// Fakes only (in-memory settings and history, no shell is started); a fixed clock for the relative times.
@MainActor
struct CommandHistorySnapshotTests {
    enum State: String, CaseIterable {
        case list, filtered, empty, integrationOff, recordingOff, error
    }

    private static let project = URL(filePath: "/projects/maple", directoryHint: .isDirectory)
    private static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private static let paneHeight: CGFloat = 900
    private static let minute: TimeInterval = 60
    private static let hour: TimeInterval = 3600

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
        return calendar
    }

    private static let entries = [
        CommandHistoryEntry(command: "swift build", lastRunAt: now - 2 * minute, lastExitStatus: 0, runCount: 3),
        CommandHistoryEntry(command: "make test", lastRunAt: now - 25 * minute, lastExitStatus: 2, runCount: 1),
        CommandHistoryEntry(command: "git status", lastRunAt: now - 2 * hour, lastExitStatus: 0, runCount: 2),
        CommandHistoryEntry(
            command: "git log --oneline --graph --decorate --all -- Sources/MapleKit/Networking/RequestBuilder.swift",
            lastRunAt: now - 3 * hour, lastExitStatus: 0, runCount: 1
        ),
    ]

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.small, .extraLarge], ["en", "vi"])
    func card(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for state in State.allCases {
            for (appearanceName, appearance) in SnapshotRenderer.appearances {
                let fixture = WorkspaceFixture()
                let workspace = try await Self.workspace(fixture, state: state)
                let window = SnapshotRenderer.window(
                    with: ProjectWindowContent(viewModel: workspace)
                        .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
                        .environment(\.locale, Locale(identifier: language)),
                    appearance: appearance
                )
                await Self.open(workspace, state: state)
                try await SnapshotRenderer.render(
                    window, name: "p2-history-\(state.rawValue)-\(size.rawValue)-\(language)",
                    appearance: appearanceName, in: directory
                )
                window.close()
                workspace.close()
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.small, .extraLarge], ["en", "vi"])
    func settings(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let factor = size.scale.factor
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let view = GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: FakeSettingsStore()))
                .padding(Layout.panelGutter)
                .background { ShellGlassBackground() }
                .appTheme(TextSizeSnapshotTests.theme(size))
                .environment(\.locale, Locale(identifier: language))
            let window = SnapshotRenderer.window(
                with: view, appearance: appearance,
                size: NSSize(
                    width: (Layout.settingsWindowWidth.base * factor).rounded(),
                    height: (Self.paneHeight * factor).rounded()
                )
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.remeasure(window)
            try await SnapshotRenderer.render(
                window, name: "p2-history-settings-\(size.rawValue)-\(language)", appearance: appearanceName,
                in: directory
            )
            window.close()
        }
    }

    private static func workspace(_ fixture: WorkspaceFixture, state: State) async throws -> WorkspaceViewModel {
        let saved = [State.empty, .integrationOff].contains(state) ? [] : entries
        await fixture.commandHistory.setEntries(saved, for: project)
        if state == .error {
            await fixture.commandHistory.failEntries(with: .unreadable)
        }
        if state == .integrationOff {
            fixture.store.set(false, for: AppSettings.terminalShellIntegration)
        }
        if state == .recordingOff {
            fixture.store.set(false, for: AppSettings.terminalCommandHistory)
        }
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.selectedTab?.session as? FakeTerminalSession)
        session.simulateShellIntegrationStatus(.active)
        workspace.commandHistory.now = { now }
        workspace.commandHistory.calendar = calendar
        return workspace
    }

    private static func open(_ workspace: WorkspaceViewModel, state: State) async {
        workspace.showCommandHistory()
        await workspace.commandHistory.lastTask?.value
        if state == .filtered {
            workspace.commandHistory.query = "git"
        }
        if state == .list {
            workspace.commandHistory.moveSelection(by: 1)
        }
    }
}
