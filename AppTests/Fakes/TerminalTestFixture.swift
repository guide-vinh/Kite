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

    func makeViewModel() -> TerminalTabsViewModel {
        TerminalTabsViewModel(
            loader: loader,
            sessionProvider: sessionProvider,
            settings: settings,
            projectRoot: projectRoot,
            logger: Logger(subsystem: "kite.tests", category: "TerminalTabsViewModelTests")
        )
    }

    /// A view model whose environment is ready and whose first tab is open.
    func makeActivatedViewModel() async -> TerminalTabsViewModel {
        await loader.load()
        let viewModel = makeViewModel()
        await viewModel.activate()
        return viewModel
    }

    /// The fake session shown in `tab`, or `nil`.
    func session(of tab: TerminalTab?) -> FakeTerminalSession? {
        tab?.session as? FakeTerminalSession
    }
}
