import CoreKit
import Foundation
import Observation

/// Resolves the user's login-shell environment once per app run and publishes it.
///
/// Built once by `AppEnvironment`, which starts `load()` at launch. Terminal tabs and git calls wait for `.ready`.
/// `load()` resolves at most once: a call while one is running waits for it, a call after `.ready` returns at once.
@MainActor
@Observable
final class ShellEnvironmentLoader {
    enum State: Equatable {
        case loading
        case ready(ShellEnvironment)
    }

    private(set) var state: State = .loading

    @ObservationIgnored private let provider: any ShellEnvironmentProvider
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    init(provider: any ShellEnvironmentProvider) {
        self.provider = provider
    }

    func load() async {
        if let loadTask {
            await loadTask.value
            return
        }
        guard state == .loading else {
            return
        }
        let provider = provider
        let task = Task { [weak self] in
            let environment = await provider.resolve()
            self?.state = .ready(environment)
        }
        loadTask = task
        await task.value
    }
}
