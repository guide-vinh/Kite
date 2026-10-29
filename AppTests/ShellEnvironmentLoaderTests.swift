import CoreKit
import Foundation
@testable import Kite
import Testing

@MainActor
struct ShellEnvironmentLoaderTests {
    private let environment = TerminalTestFixture.loginEnvironment

    @Test func startsLoading() {
        let loader = ShellEnvironmentLoader(provider: FakeShellEnvironmentProvider(environment: environment))
        #expect(loader.state == .loading)
    }

    @Test func isReadyAfterLoad() async {
        let provider = FakeShellEnvironmentProvider(environment: environment)
        let loader = ShellEnvironmentLoader(provider: provider)
        await loader.load()
        #expect(loader.state == .ready(environment))
        #expect(await provider.resolveCount == 1)
    }

    @Test func resolvesOnlyOnceForConcurrentAndLaterLoads() async {
        let provider = FakeShellEnvironmentProvider(environment: environment, suspendsUntilReleased: true)
        let loader = ShellEnvironmentLoader(provider: provider)
        let first = Task { await loader.load() }
        let second = Task { await loader.load() }
        #expect(await waitUntil { await provider.resolveCount == 1 })
        #expect(loader.state == .loading)
        await provider.release()
        await first.value
        await second.value
        await loader.load()
        #expect(loader.state == .ready(environment))
        #expect(await provider.resolveCount == 1)
    }
}
