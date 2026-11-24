import CoreKit
import Foundation
@testable import Kite
import os

/// Three neutral sample projects behind one picker and one registry, wired to fakes only, with the windows model, the
/// router (its bring-forward calls recorded) and the rail's coordinator over a recording AppKit stand-in (brief 42c).
@MainActor
struct ProjectWindowsFixture {
    nonisolated static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    nonisolated static let meadow = URL(filePath: "/Developer/meadow", directoryHint: .isDirectory)
    nonisolated static let lantern = URL(filePath: "/Developer/lantern", directoryHint: .isDirectory)
    static let all = [harbor, meadow, lantern]

    /// Records the router's bring-forward calls.
    @MainActor
    final class Fronted {
        private(set) var ids: [ProjectWindowID] = []

        func record(_ id: ProjectWindowID) {
            ids.append(id)
        }
    }

    let workspace: WorkspaceFixture
    let loader: ShellEnvironmentLoader
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry
    let windows: ProjectWindowsModel
    let router: ProjectWindowRouter
    let fronted = Fronted()
    let appKit = FakeProjectWindowSwitcher()
    let coordinator: ProjectWindowCoordinator

    var store: FakeSettingsStore {
        workspace.store
    }

    var sessionProvider: FakeTerminalSessionProvider {
        workspace.sessionProvider
    }

    /// `gitResult`: what every project's git status returns; `fileInfo`: the files' Get Info; `loadRestorable`: the
    /// launch restore's records.
    init(
        target: ProjectOpenTarget = .currentWindow,
        sessions: [FakeTerminalSession] = [],
        gitResult: Result<GitRepositoryStatus, GitError> = .failure(.notARepository),
        fileInfo: FakeFileInfoProvider = FakeFileInfoProvider(),
        loadRestorable: @escaping @MainActor () async -> [ProjectWindowRecord] = { [] }
    ) {
        let workspace = WorkspaceFixture(gitResult: gitResult, fileInfo: fileInfo)
        workspace.sessionProvider.queued = sessions
        workspace.store.set(target, for: AppSettings.projectOpenTarget)
        let loader = ShellEnvironmentLoader(provider: workspace.provider)
        self.workspace = workspace
        self.loader = loader
        picker = ProjectPickerViewModel(
            store: workspace.store, picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: Set(Self.all)),
            appName: "Kite", logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
        let registry = WorkspaceRegistry(store: workspace.store, logger: WorkspaceFixture.logger) {
            workspace.makeWorkspace(project: $0.url, loader: loader)
        }
        workspaces = registry
        let windows = ProjectWindowsModel(
            store: workspace.store, logger: WorkspaceFixture.logger, loadRestorable: loadRestorable
        )
        self.windows = windows
        let fronted = fronted
        router = ProjectWindowRouter(windows: windows, settings: workspace.store) { fronted.record($0) }
        coordinator = ProjectWindowCoordinator(windows: windows, workspaces: registry, fronting: appKit)
    }

    /// A window with a view that holds `urls` (the first planned, the others added; the last added is active), with a
    /// claimed workspace for each, as `ProjectWindowView` leaves it.
    func window(_ urls: [URL], token: UUID = UUID()) -> ProjectWindowID {
        let id = windows.makeWindow(with: urls[0])
        _ = windows.claim(id, token: token)
        for url in urls.dropFirst() {
            windows.add(url, to: id)
        }
        for url in urls {
            _ = workspaces.workspace(for: Project(url: url))
        }
        return id
    }

    /// Resolves the (fake) login-shell environment and opens the project's first terminal tab, as its panel does.
    func startTerminal(_ url: URL) async {
        await loader.load()
        await workspace(url)?.terminal.activate()
    }

    func workspace(_ url: URL) -> WorkspaceViewModel? {
        workspaces.existingWorkspace(for: url)
    }

    /// The hooks the window `id`'s view would install.
    func hooks(
        _ id: ProjectWindowID,
        screen: ProjectWindowScreenState = ProjectWindowScreenState()
    ) -> ProjectWindowHooks {
        ProjectWindowHooks(
            id: id, windows: windows, workspaces: windows.projects(in: id).compactMap(workspace(_:)), screen: screen,
            windowSwitcher: nil, projectSwitcher: nil
        )
    }

    /// Ends every open workspace (terminal sessions, layout).
    func close() {
        for url in workspaces.openProjectURLs {
            workspaces.close(url)
        }
    }
}
