import CoreKit
import Observation

/// Resolves the user's shell environment once per app run and publishes it.
///
/// `load()` is strictly idempotent: the provider is asked exactly once. A call made while resolving waits for that
/// same resolution; a call made afterwards returns at once. The shell integration is installed in the same step, at
/// the same time (FR-TERM-19): the environment is published once both are done, so the first tab is not delayed by
/// more than the install's own write.
@MainActor
@Observable
final class ShellEnvironmentLoader {
    enum State: Equatable {
        case loading
        case ready(ShellEnvironment)
    }

    private(set) var state: State
    /// The installed shell integration once `state` is ready; `nil` before, without an installer, or when the install
    /// failed.
    private(set) var shellIntegration: ShellIntegrationSetup?

    @ObservationIgnored private let provider: any ShellEnvironmentProvider
    @ObservationIgnored private let shellIntegrationPreparer: ShellIntegrationPreparer?
    /// The one resolution; `nil` until the first `load()`.
    @ObservationIgnored private var resolution: Task<Void, Never>?

    /// - Parameter shellIntegrationPreparer: installs the shell integration; `nil` (tests) installs nothing.
    init(provider: any ShellEnvironmentProvider, shellIntegrationPreparer: ShellIntegrationPreparer? = nil) {
        self.provider = provider
        self.shellIntegrationPreparer = shellIntegrationPreparer
        state = .loading
    }

    func load() async {
        if let resolution {
            await resolution.value
            return
        }
        let provider = provider
        let preparer = shellIntegrationPreparer
        let resolution = Task { [weak self] in
            async let setup = preparer?.prepare()
            let environment = await provider.resolve()
            self?.shellIntegration = await setup
            self?.state = .ready(environment)
        }
        self.resolution = resolution
        await resolution.value
    }
}
