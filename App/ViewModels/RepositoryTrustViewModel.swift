import CoreKit
import Foundation
import Observation

/// The trust step's questions (`RepositoryTrustGate`), app-wide: each shows as a sheet in the window of its `origin`
/// (`RepositoryTrustDialog`). "Trust and Continue" remembers the repository (its git common folder) with the
/// fingerprint of what it would run (`AppSettings.trustedRepositories`), so the question comes back only when that
/// list changes. "Run Without Repository Hooks" and Cancel are remembered for nothing.
@MainActor
@Observable
final class RepositoryTrustViewModel: RepositoryTrustPrompting {
    /// The open questions, oldest first; each window shows the first of its own.
    private(set) var requests: [RepositoryTrustRequest] = []

    @ObservationIgnored private var waiting: [UUID: CheckedContinuation<RepositoryTrustDecision, Never>] = [:]
    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
    }

    func decide(_ request: RepositoryTrustRequest) async -> RepositoryTrustDecision {
        if isTrusted(request.report) {
            return .withRepositoryHooks
        }
        return await withCheckedContinuation { continuation in
            waiting[request.id] = continuation
            requests.append(request)
        }
    }

    /// The question the window of `project` shows now.
    func request(shownIn project: URL) -> RepositoryTrustRequest? {
        let path = Self.comparable(project)
        return requests.first { Self.comparable($0.origin) == path }
    }

    /// "Trust and Continue" (the default button): remembered; every open question about the same repository and the
    /// same code is answered with it too.
    func trust(_ request: RepositoryTrustRequest) {
        guard waiting[request.id] != nil else { return }
        var trusted = store.value(for: AppSettings.trustedRepositories)
        trusted[request.report.repositoryID] = request.report.fingerprint
        store.set(trusted, for: AppSettings.trustedRepositories)
        for open in requests where isTrusted(open.report) {
            resolve(open, with: .withRepositoryHooks)
        }
    }

    /// "Run Without Repository Hooks": this action only; offered only when hooks are all the repository runs.
    func runWithoutHooks(_ request: RepositoryTrustRequest) {
        guard request.offersRunWithoutHooks else { return }
        resolve(request, with: .withoutRepositoryHooks)
    }

    /// Cancel, Esc or the sheet's dismissal: nothing runs.
    func cancel(_ request: RepositoryTrustRequest) {
        resolve(request, with: .cancelled)
    }

    private func isTrusted(_ report: RepositoryCodeReport) -> Bool {
        store.value(for: AppSettings.trustedRepositories)[report.repositoryID] == report.fingerprint
    }

    private func resolve(_ request: RepositoryTrustRequest, with decision: RepositoryTrustDecision) {
        guard let continuation = waiting.removeValue(forKey: request.id) else { return }
        requests.removeAll { $0.id == request.id }
        continuation.resume(returning: decision)
    }

    private static func comparable(_ url: URL) -> String {
        url.standardizedFileURL.path(percentEncoded: false)
    }
}
