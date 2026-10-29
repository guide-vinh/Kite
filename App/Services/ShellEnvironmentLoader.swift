import CoreKit
import Observation

/// Resolves the user's shell environment once per app run and publishes it.
///
/// `load()` is strictly idempotent: the provider is asked exactly once. A call made while resolving waits for that
/// same resolution; a call made afterwards returns at once.
@MainActor
@Observable
final class ShellEnvironmentLoader {
    enum State: Equatable {
        case loading
        case ready(ShellEnvironment)
    }

    private(set) var state: State

    @ObservationIgnored private let provider: any ShellEnvironmentProvider
    /// The one resolution; `nil` until the first `load()`.
    @ObservationIgnored private var resolution: Task<Void, Never>?

    init(provider: any ShellEnvironmentProvider) {
        self.provider = provider
        state = .loading
    }

    func load() async {
        if let resolution {
            await resolution.value
            return
        }
        let provider = provider
        let resolution = Task { [weak self] in
            let environment = await provider.resolve()
            self?.state = .ready(environment)
        }
        self.resolution = resolution
        await resolution.value
    }
}
