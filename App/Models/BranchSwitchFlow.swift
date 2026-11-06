import CoreKit

/// The switch flow as a pure state machine (git spec §3, brief 29B G):
/// `list → switching → (closed | refused(files) | failed(output) | confirmStash → stashing → (closed | stashKept))`.
/// It decides; `BranchPopupViewModel` runs what it decides. An event that does not apply to the phase changes nothing.
struct BranchSwitchFlow: Sendable, Equatable {
    /// The git command a transition asks for.
    enum Command: Sendable, Equatable {
        case run(BranchSwitchTarget)
        case stashAndSwitch(BranchSwitchTarget)
        /// Stop the command that is running.
        case cancelRunning
    }

    private(set) var phase: BranchSwitchPhase = .list

    /// Applies `event`; returns the command to run, if any.
    @discardableResult
    mutating func apply(_ event: BranchSwitchEvent) -> Command? {
        switch event {
        case let .start(target): start(target)
        case .progressDelayElapsed: showProgress()
        case .succeeded: finish()
        case let .failed(error): fail(error)
        case .cancel: cancel()
        case .requestStash: requestStash()
        case .confirmStash: confirmStash()
        case .retry: retry()
        }
    }

    private mutating func start(_ target: BranchSwitchTarget) -> Command? {
        guard phase == .list else { return nil }
        phase = .switching(target, showsProgress: false)
        return .run(target)
    }

    private mutating func showProgress() -> Command? {
        switch phase {
        case let .switching(target, _): phase = .switching(target, showsProgress: true)
        case let .stashing(target, _): phase = .stashing(target, showsProgress: true)
        default: break
        }
        return nil
    }

    private mutating func finish() -> Command? {
        if phase.isRunning {
            phase = .closed
        }
        return nil
    }

    private mutating func fail(_ error: GitError) -> Command? {
        switch phase {
        case let .switching(target, _):
            phase = Self.phase(after: error, target: target, step: target.step)
        case let .stashing(target, _):
            phase = Self.phase(after: error, target: target, step: .stashing)
        default:
            break
        }
        return nil
    }

    private static func phase(
        after error: GitError,
        target: BranchSwitchTarget,
        step: BranchGitStep
    ) -> BranchSwitchPhase {
        let message = BranchPopupText.failure(error, during: step)
        switch error {
        case let .wouldOverwrite(files): return .refused(target, files: files)
        case let .switchFailed(output): return .failed(target, message: message, output: output)
        case .switchFailedAfterStash: return .stashKept(target)
        default: return .failed(target, message: message, output: nil)
        }
    }

    /// Esc: stops a running switch, steps back from the confirmation, closes the rest. A stash is not stopped halfway:
    /// the changes are moving, so it runs to its end.
    private mutating func cancel() -> Command? {
        switch phase {
        case .stashing:
            return nil
        case .switching:
            phase = .closed
            return .cancelRunning
        case let .confirmStash(target, files):
            phase = .refused(target, files: files)
            return nil
        case .list, .refused, .failed, .stashKept, .closed:
            phase = .closed
            return nil
        }
    }

    private mutating func requestStash() -> Command? {
        if case let .refused(target, files) = phase {
            phase = .confirmStash(target, files: files)
        }
        return nil
    }

    private mutating func confirmStash() -> Command? {
        guard case let .confirmStash(target, _) = phase else { return nil }
        phase = .stashing(target, showsProgress: false)
        return .stashAndSwitch(target)
    }

    private mutating func retry() -> Command? {
        switch phase {
        case let .failed(target, _, _), let .stashKept(target):
            phase = .switching(target, showsProgress: false)
            return .run(target)
        default:
            return nil
        }
    }
}
