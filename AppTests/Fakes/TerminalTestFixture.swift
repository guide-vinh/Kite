import CoreKit
import Foundation
@testable import Kite
import os

/// Builds a `TerminalTabsViewModel` wired to fakes, with a ready (or suspended) shell environment.
@MainActor
struct TerminalTestFixture {
    static let shell = URL(filePath: "/bin/zsh")
    static let loginEnvironment = ShellEnvironment(shell: shell, variables: ["PATH": "/bin"], source: .loginShell)

    let projectRoot = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    let settings = FakeSettingsStore()
    let aiToolLocator = FakeAIToolLocator()
    let announcer = FakeProjectRailAnnouncer()
    /// No settings file by default: Claude Code's plain lines.
    let claudeLaunch = FakeClaudeLaunchSettings()
    let sessionProvider = FakeTerminalSessionProvider()
    let environmentProvider: FakeShellEnvironmentProvider
    let loader: ShellEnvironmentLoader

    init(environment: ShellEnvironment = Self.loginEnvironment, suspendsUntilReleased: Bool = false) {
        environmentProvider = FakeShellEnvironmentProvider(
            environment: environment,
            suspendsUntilReleased: suspendsUntilReleased
        )
        loader = ShellEnvironmentLoader(provider: environmentProvider)
    }

    /// A settings model over `settings`, read now (set stored values before calling it).
    func makeAppearanceSettings() -> AppearanceSettingsViewModel {
        AppearanceSettingsViewModel(store: settings, appearanceApplier: FakeAppearanceApplier())
    }

    /// - Parameter appearance: the shared settings model (pass one to several view models to model several
    ///   windows); a new one over `settings` when `nil`.
    /// - Parameter memory: where the tabs are remembered (`+Restore`); `nil` (the default): never read or written.
    /// - Parameter newTabPlacement: where ⌘T starts its shell (`+NewTabFolder`); `nil` (the default): the root.
    /// - Parameter openProjects: the rail's projects New AI Session names sessions among (HUB-C); none by default.
    func makeViewModel(
        appearance: AppearanceSettingsViewModel? = nil, memory: TerminalTabsMemory? = nil,
        newTabPlacement: TerminalNewTabPlacement? = nil, openProjects: [URL] = [], projectRoot: URL? = nil
    ) -> TerminalTabsViewModel {
        TerminalTabsViewModel(
            loader: loader,
            sessionProvider: sessionProvider,
            appearance: appearance ?? makeAppearanceSettings(),
            projectRoot: projectRoot ?? self.projectRoot,
            logger: Logger(subsystem: "kite.tests", category: "TerminalTabsViewModelTests"),
            aiSession: AISessionServices(
                toolLocator: aiToolLocator, settings: settings, announcer: announcer, openProjects: { openProjects },
                claudeLaunch: claudeLaunch
            ),
            memory: memory,
            newTabPlacement: newTabPlacement
        )
    }

    /// A memory over `settings` in which only `existingFolders` exist (no file system access).
    func memory(existingFolders: Set<URL> = [], folderReadTimeout: Duration = .seconds(1)) -> TerminalTabsMemory {
        TerminalTabsMemory(
            store: settings,
            folderExists: { existingFolders.contains($0.standardizedFileURL) },
            folderReadTimeout: folderReadTimeout
        )
    }

    /// A placement over `settings` in which only `existingFolders` exist (no file system access).
    func newTabPlacement(
        existingFolders: Set<URL> = [], folderReadTimeout: Duration = .seconds(1)
    ) -> TerminalNewTabPlacement {
        TerminalNewTabPlacement(
            store: settings,
            folderExists: { existingFolders.contains($0.standardizedFileURL) },
            folderReadTimeout: folderReadTimeout
        )
    }

    /// A view model whose environment is ready and whose first tab is open.
    func makeActivatedViewModel(appearance: AppearanceSettingsViewModel? = nil) async -> TerminalTabsViewModel {
        await loader.load()
        let viewModel = makeViewModel(appearance: appearance)
        await viewModel.activate()
        return viewModel
    }

    /// The fake session shown in `tab`, or `nil`.
    func session(of tab: TerminalTab?) -> FakeTerminalSession? {
        tab?.session as? FakeTerminalSession
    }
}
