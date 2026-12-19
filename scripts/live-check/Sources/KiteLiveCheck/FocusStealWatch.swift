import Foundation
import LiveCheckCore

/// LIVEFREE, `--mode background`: polls the frontmost app every `Timing.focusStealPoll` for the whole run and
/// classifies each time the copy comes to the front (`FocusStealPolicy`): right after a harness step (`noteStep`)
/// is a focus steal, logged with the step and counted; otherwise the person brought it forward, which is logged only.
/// Read-only: it never activates or sends anything.
@MainActor
final class FocusStealWatch {
    private let reader: FrontmostAppReader
    private let identity: CopyIdentity
    private let console: Console
    private let clock = ContinuousClock()
    private var lastStep: (name: String, at: ContinuousClock.Instant)?
    private var wasCopy = false
    private var task: Task<Void, Never>?
    private(set) var steals: [String] = []
    private(set) var byThePerson = 0

    init(identity: CopyIdentity, console: Console) {
        self.identity = identity
        self.console = console
        reader = FrontmostAppReader(identity: identity)
    }

    func noteStep(_ name: String) {
        lastStep = (name, clock.now)
    }

    func start() {
        wasCopy = isCopyFrontmost
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.poll()
                try? await Task.sleep(for: Timing.focusStealPoll) // try?: a cancelled sleep ends the loop above.
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private var isCopyFrontmost: Bool {
        identity.isCopy(bundleID: reader.frontmostBundleID)
    }

    private func poll() {
        let now = isCopyFrontmost
        let since = lastStep.map { clock.now - $0.at }
        switch FocusStealPolicy
            .classify(wasCopy: wasCopy, isCopy: now, lastStep: lastStep?.name, sinceLastStep: since)
        {
        case .none:
            break
        case let .takenBy(step):
            steals.append(step)
            console.line("FOCUS TAKEN: the copy came to the front right after \(step)")
        case .byThePerson:
            byThePerson += 1
            console.line("the copy came to the front with no harness step just before (the person)")
        }
        wasCopy = now
    }
}
