import CoreKit
import Foundation
@testable import Kite
import Testing

/// GITTRUST: the trust step's questions — remembered per repository and fingerprint, asked again when the list
/// changes, Cancel and "Run Without Repository Hooks" never remembered, the hookless choice only for hooks.
@MainActor
struct RepositoryTrustViewModelTests {
    typealias Samples = RepositoryTrustSamples

    /// Starts `decide` and waits until its question is open.
    private func ask(
        _ model: RepositoryTrustViewModel, _ request: RepositoryTrustRequest
    ) async -> Task<RepositoryTrustDecision, Never> {
        let task = Task { await model.decide(request) }
        #expect(await Poll.until { model.requests.contains { $0.id == request.id } })
        return task
    }

    @Test func trustIsRememberedAndAChangedListAsksAgain() async {
        let store = FakeSettingsStore()
        let model = RepositoryTrustViewModel(store: store)
        let first = Samples.request(Samples.hooksOnly)
        let answer = await ask(model, first)
        #expect(model.request(shownIn: Samples.project) == first)

        model.trust(first)

        #expect(await answer.value == .withRepositoryHooks)
        #expect(model.requests.isEmpty)
        #expect(store.value(for: AppSettings.trustedRepositories)[Samples.repositoryID] == Samples.hooksOnly
            .fingerprint)
        // Same code: no question, even from a fresh model over the same settings.
        let fresh = RepositoryTrustViewModel(store: store)
        #expect(await fresh.decide(Samples.request(Samples.hooksOnly)) == .withRepositoryHooks)
        #expect(fresh.requests.isEmpty)
        // A changed list asks again.
        let changed = Samples.request(Samples.mixed)
        let again = await ask(fresh, changed)
        fresh.cancel(changed)
        #expect(await again.value == .cancelled)
    }

    /// Supervisor review: trust, then the hook's body is edited (same name): the next action asks again.
    @Test func aHookEditedAfterTrustAsksAgain() async {
        let model = RepositoryTrustViewModel(store: FakeSettingsStore())
        func report(_ digest: String) -> RepositoryCodeReport {
            RepositoryCodeReport(repositoryID: Samples.repositoryID, items: [
                RepositoryCodeItem(kind: .hook, name: "pre-commit", contentDigest: digest),
            ])
        }
        let first = Samples.request(report("sha256:aaaa"))
        let trusted = await ask(model, first)
        model.trust(first)
        #expect(await trusted.value == .withRepositoryHooks)
        #expect(await model.decide(Samples.request(report("sha256:aaaa"))) == .withRepositoryHooks)

        let edited = Samples.request(report("sha256:bbbb"))
        let again = await ask(model, edited)
        #expect(model.requests == [edited])
        model.cancel(edited)
        #expect(await again.value == .cancelled)
    }

    @Test func cancelAndRunWithoutHooksAreNotRemembered() async {
        let store = FakeSettingsStore()
        let model = RepositoryTrustViewModel(store: store)
        let cancelled = Samples.request(Samples.hooksOnly)
        let first = await ask(model, cancelled)
        model.cancel(cancelled)
        #expect(await first.value == .cancelled)

        let hookless = Samples.request(Samples.hooksOnly)
        let second = await ask(model, hookless)
        model.runWithoutHooks(hookless)
        #expect(await second.value == .withoutRepositoryHooks)

        #expect(store.value(for: AppSettings.trustedRepositories).isEmpty)
        let third = await ask(model, Samples.request(Samples.hooksOnly))
        model.requests.forEach(model.cancel)
        #expect(await third.value == .cancelled)
    }

    @Test func runWithoutHooksIsOnlyOfferedForHooks() async {
        let model = RepositoryTrustViewModel(store: FakeSettingsStore())
        let request = Samples.request(Samples.mixed)
        #expect(!request.offersRunWithoutHooks)
        #expect(Samples.request(Samples.hooksOnly).offersRunWithoutHooks)
        let answer = await ask(model, request)

        model.runWithoutHooks(request)

        #expect(model.requests == [request], "the question stays open")
        model.cancel(request)
        #expect(await answer.value == .cancelled)
    }

    @Test func trustAnswersEveryOpenQuestionAboutTheSameCode() async {
        let model = RepositoryTrustViewModel(store: FakeSettingsStore())
        let commit = Samples.request(Samples.hooksOnly, action: .commit)
        let stage = Samples.request(Samples.hooksOnly, action: .stage)
        let other = RepositoryTrustRequest(
            action: .stage,
            report: RepositoryCodeReport(repositoryID: "/home/sample/Other/.git", items: Samples.hooksOnly.items),
            origin: URL(filePath: "/home/sample/Other", directoryHint: .isDirectory)
        )
        let answers = await [ask(model, commit), ask(model, stage), ask(model, other)]

        model.trust(commit)

        #expect(await answers[0].value == .withRepositoryHooks)
        #expect(await answers[1].value == .withRepositoryHooks)
        #expect(model.requests == [other], "another repository is still asked")
        #expect(model.request(shownIn: Samples.project) == nil)
        #expect(model.request(shownIn: other.origin) == other)
        model.cancel(other)
        #expect(await answers[2].value == .cancelled)
    }

    @Test func theGateAsksNothingWhenTheRepositoryRunsNothingOfItsOwn() async throws {
        let model = RepositoryTrustViewModel(store: FakeSettingsStore())
        let inspector = FakeRepositoryCodeInspector(.success(Samples.empty))
        let gate = RepositoryTrustGate(inspector: inspector, prompter: model)

        let decision = try await gate.authorize(.commit, in: Samples.project, origin: Samples.project)

        #expect(decision == .withRepositoryHooks)
        #expect(model.requests.isEmpty)
        #expect(inspector.calls == 1)
    }

    @Test func aFailedCheckThrowsAndAsksNothing() async {
        let model = RepositoryTrustViewModel(store: FakeSettingsStore())
        let gate = RepositoryTrustGate(inspector: FakeRepositoryCodeInspector(.failure(.gitNotFound)), prompter: model)

        await #expect(throws: GitError.gitNotFound) {
            try await gate.authorize(.stage, in: Samples.project, origin: Samples.project)
        }
        #expect(model.requests.isEmpty)
    }

    @Test func theFingerprintCoversKindNameAndValue() {
        let base = RepositoryCodeReport(
            repositoryID: "r",
            items: [RepositoryCodeItem(kind: .command, name: "a", value: "b")]
        )
        let renamed = RepositoryCodeReport(
            repositoryID: "r",
            items: [RepositoryCodeItem(kind: .command, name: "a2", value: "b")]
        )
        let revalued = RepositoryCodeReport(
            repositoryID: "r",
            items: [RepositoryCodeItem(kind: .command, name: "a", value: "c")]
        )
        let rekinded = RepositoryCodeReport(
            repositoryID: "r",
            items: [RepositoryCodeItem(kind: .hooksPath, name: "a", value: "b")]
        )
        let digested = RepositoryCodeReport(repositoryID: "r", items: [
            RepositoryCodeItem(kind: .command, name: "a", value: "b", contentDigest: "sha256:00"),
        ])
        #expect(Set([base, renamed, revalued, rekinded, digested].map(\.fingerprint)).count == 5)
        #expect(base.fingerprint == RepositoryCodeReport(repositoryID: "other", items: base.items).fingerprint)
    }
}
