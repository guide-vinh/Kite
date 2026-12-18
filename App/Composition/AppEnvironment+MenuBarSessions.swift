import AppKit
import CoreKit
import os
import ProcessKit
import SwiftUI

/// The menu bar's AI sessions (steps 51, 52): the view model over the workspaces, the status item controller that
/// shows it, and the agent tabs' facts feed (read only while the icon is shown or a sessions board is visible). Under
/// tests the host is inert (no status item, no panel), as the notification poster is. Nothing here is a singleton: the
/// environment owns the controller, the controller owns the view model and the status item.
extension AppEnvironment {
    struct MenuBarSessionsParts {
        let store: any SettingsStore
        let registry: WorkspaceRegistry
        let windows: ProjectWindowsModel
        let switcher: AppKitProjectWindowSwitcher
        let projectRouter: ProjectWindowRouter
        let rail: ProjectRailViewModel
        let appearance: AppearanceSettingsViewModel
        /// Reads the AI tool's own session files (FR-TERM-89).
        let factsReader: any AgentSessionFactsReading
        /// Finds a Claude process's own pid file; RCRESUME2 reads Remote Control turned on inside a session there.
        let claudeLocator: any ClaudeSessionLocating
        /// Reads the AI tools' account usage; `nil` under tests.
        let usageReader: (any AccountUsageReading)?
        /// Whether a sessions board is on screen (G3): the facts are wanted then too.
        let boardIsVisible: @MainActor () -> Bool
    }

    /// A row goes where a notification click goes (`TerminalNotificationRouter`); Open Kite brings Kite and a
    /// project window forward as a Dock click does (`ProjectWindowRouter.reopenApp`); detection is the rail's one
    /// poller.
    static func menuBarSessions(
        _ parts: MenuBarSessionsParts, appName: String, isUnderTest: Bool, logger: Logger
    ) -> MenuBarStatusItemController {
        let windows = parts.windows
        let switcher = parts.switcher
        let rail = parts.rail
        let projectRouter = parts.projectRouter
        let router = TerminalNotificationRouter(windows: windows, workspaces: parts.registry) {
            switcher.bringForward(window: $0)
        }
        let viewModel = MenuBarSessionsViewModel(
            source: parts.registry, store: parts.store,
            usage: AccountUsageViewModel(store: parts.store, reader: parts.usageReader),
            frontProject: { windows.frontProject },
            openTarget: { router.open($0) },
            openApp: { openKite(projectRouter) },
            startDetection: { rail.startPolling() }
        )
        let boardIsVisible = parts.boardIsVisible
        let launchOptions: any AgentLaunchOptionsReading = isUnderTest
            ? NoAgentLaunchOptionsReader()
            : SysctlAgentLaunchOptionsReader(logger: logger, sessionFiles: parts.claudeLocator)
        parts.registry.agentFacts = TerminalAgentFactsFeed(
            reader: parts.factsReader, launchOptions: launchOptions
        ) { [weak viewModel] in
            (viewModel?.isShown ?? false) || boardIsVisible()
        }
        let host: any MenuBarStatusItemHosting = isUnderTest
            ? InertMenuBarStatusItemHost() : AppKitMenuBarStatusItemHost(logger: logger)
        let appearance = parts.appearance
        return MenuBarStatusItemController(viewModel: viewModel, host: host, appName: appName) { actions in
            AnyView(
                MenuBarSessionsView(viewModel: viewModel, actions: actions, appName: appName)
                    .appTheme(appearance)
            )
        }
    }

    /// The readers of the AI tools' own session files (FR-TERM-89, CHATVIEW): ProcessKit's facts reader, with the
    /// config folders taken at each read from the resolved login-shell environment (`CLAUDE_CONFIG_DIR`, `CODEX_HOME`,
    /// else the home folder's defaults), and the Claude session locator it shares with the Chat view (Settings
    /// override first, then the process's own `CLAUDE_CONFIG_DIR`). Under tests and renders both are the "none"
    /// readers, so no test reads the developer's own files.
    static func agentSessionReaders(
        isUnderTest: Bool, loader: ShellEnvironmentLoader, store: any SettingsStore, logger: Logger
    ) -> (facts: any AgentSessionFactsReading, locator: any ClaudeSessionLocating) {
        guard !isUnderTest else {
            return (NoAgentSessionFactsReader(), NoClaudeSessionLocator())
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let directories: @Sendable () async -> AgentConfigDirectories = { @MainActor in
            await loader.load()
            // `load()` returns once the environment is ready: `.loading` is not seen here (it would mean the defaults).
            let variables: [String: String] = switch loader.state {
            case let .ready(environment): environment.variables
            case .loading: [:]
            }
            return AgentConfigDirectories(environment: variables, homeDirectory: home)
        }
        let locator = ClaudeSessionLocator(
            overrideFolder: { @MainActor in claudeConfigFolderOverride(store) },
            loginShellFolder: { await directories().claude },
            homeDirectory: home, logger: logger
        )
        let facts = AgentSessionFactsReader(configDirectories: directories, claudeLocator: locator, logger: logger)
        return (facts, locator)
    }

    /// The Settings override of Claude Code's config folder, when it is an absolute path.
    static func claudeConfigFolderOverride(_ store: any SettingsStore) -> URL? {
        guard let path = store.value(for: AppSettings.claudeConfigFolderOverride),
              path.hasPrefix(absolutePathPrefix)
        else {
            return nil
        }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private static let absolutePathPrefix = "/"

    private static func openKite(_ router: ProjectWindowRouter) {
        AppActivator.activate()
        router.reopenApp(frontsWindow: true)
    }
}
