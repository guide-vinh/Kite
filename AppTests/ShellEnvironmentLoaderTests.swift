import CoreKit
import Foundation
@testable import Kite
import Testing

@MainActor
struct ShellEnvironmentLoaderTests {
    private let provider = FakeShellEnvironmentProvider()

    @Test func startsLoading() async {
        let loader = ShellEnvironmentLoader(provider: provider)
        #expect(loader.state == .loading)
        #expect(await provider.callCount == 0)
    }

    @Test func loadBecomesReadyWithTheProvidersEnvironment() async {
        let loader = ShellEnvironmentLoader(provider: provider)
        await loader.load()
        #expect(loader.state == .ready(FakeShellEnvironmentProvider.sample))
        #expect(await provider.callCount == 1)
    }

    @Test func concurrentAndRepeatedLoadsResolveExactlyOnce() async {
        await provider.hold()
        let loader = ShellEnvironmentLoader(provider: provider)
        let first = Task { await loader.load() }
        let second = Task { await loader.load() }
        let third = Task { await loader.load() }
        #expect(await Poll.until { await provider.callCount == 1 })
        #expect(loader.state == .loading)
        await provider.release()
        await first.value
        await second.value
        await third.value
        #expect(loader.state == .ready(FakeShellEnvironmentProvider.sample))
        await loader.load()
        #expect(await provider.callCount == 1)
    }
}
