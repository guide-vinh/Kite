import CoreKit
import Foundation
import Observation

/// Kite's Terms & Conditions (TERMS). At launch, while the accepted version (`AppSettings.acceptedTermsVersion`) is
/// lower than `TermsVersion.current`, the Welcome window shows the terms (`TermsLaunchDialog`) and everything that
/// would put something else on screen waits or is held: launch restore and folders from the Dock wait in
/// `waitUntilAccepted()`, project opens are held and opened after Accept, the coordinator's introduction checks
/// `isAccepted`. Accept stores the current version (so a bump asks once more); Quit Kite quits without storing
/// anything. Kite → Terms & Conditions… shows the same text read-only (`TermsWindowContent`).
@MainActor
@Observable
final class TermsViewModel {
    /// What the terms work with.
    struct Dependencies {
        var store: any SettingsStore
        /// The terms this build ships (`TermsVersion.current`; another value in tests).
        var currentVersion = TermsVersion.current
        /// `false` under tests (`KITE_UNDER_TEST`): the terms count as accepted and nothing is written, so the hosted
        /// test app never waits on the dialog.
        var isRequired = true
        /// Quits the app (`NSApp.terminate`; a recorder in tests).
        var quit: @MainActor () -> Void
    }

    /// Runs after Accept (the router opens the projects it held); set by the composition root.
    @ObservationIgnored var onAccept: (@MainActor () -> Void)?
    /// Runs before Quit Kite quits (the router forgets the projects it held); set by the composition root.
    @ObservationIgnored var onQuit: (@MainActor () -> Void)?

    /// Whether the terms must still be accepted: the launch dialog is shown while this is `true`.
    private(set) var needsAcceptance: Bool
    @ObservationIgnored private let dependencies: Dependencies
    @ObservationIgnored private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        let accepted = dependencies.store.value(for: AppSettings.acceptedTermsVersion)
        needsAcceptance = dependencies.isRequired
            && TermsVersion.needsAcceptance(accepted: accepted, current: dependencies.currentVersion)
    }

    /// Whether the app may show anything else (the terms were accepted, or are not required).
    var isAccepted: Bool {
        !needsAcceptance
    }

    /// Accept: stores the current version and lets everything that waited go on.
    func accept() {
        guard needsAcceptance else {
            return
        }
        dependencies.store.set(dependencies.currentVersion, for: AppSettings.acceptedTermsVersion)
        needsAcceptance = false
        let waiting = waiters.values
        waiters.removeAll()
        for waiter in waiting {
            waiter.resume()
        }
        onAccept?()
    }

    /// Quit Kite (or Esc): quits; nothing is stored, so the next launch asks again.
    func quit() {
        onQuit?()
        dependencies.quit()
    }

    /// Returns once the terms are accepted (at once when they already are), or when the calling task is cancelled.
    func waitUntilAccepted() async {
        guard needsAcceptance else {
            return
        }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard needsAcceptance, !Task.isCancelled else {
                    continuation.resume()
                    return
                }
                waiters[id] = continuation
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.waiters.removeValue(forKey: id)?.resume()
            }
        }
    }
}
