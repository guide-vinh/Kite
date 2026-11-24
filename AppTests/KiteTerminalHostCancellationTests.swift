import CoreKit
import Foundation
@testable import Kite
import Testing

/// TEMB step 3 review: `KiteTerminalHost.shellEnvironment()` returns `nil` as soon as its task is cancelled, while the
/// login-shell environment is still loading, so a `TerminalSurface.terminate()` leaves no task waiting behind; and it
/// still returns the environment once the loader is ready.
@MainActor
struct KiteTerminalHostCancellationTests {
    private let fixture = TerminalTestFixture()

    /// What a waiting `shellEnvironment()` call returned; `nil` while it still waits.
    @MainActor
    private final class Outcome {
        var value: String?
    }

    @Test func aCancelledWaitReturnsNilAtOnceWhileTheEnvironmentLoads() async throws {
        let host = fixture.makeViewModel().host
        #expect(host.readyEnvironment == nil)
        let outcome = Outcome()
        let wait = Task {
            let environment = await host.shellEnvironment()
            outcome.value = environment == nil ? "nil" : "environment"
        }
        await Task.yield()
        #expect(outcome.value == nil, "still waiting: the loader never loads")
        wait.cancel()
        #expect(await Poll.until { outcome.value != nil })
        #expect(outcome.value == "nil")
    }

    @Test func aWaitReturnsTheEnvironmentOnceLoaded() async throws {
        let host = fixture.makeViewModel().host
        let wait = Task { await host.shellEnvironment() }
        await Task.yield()
        await fixture.loader.load()
        let environment = await wait.value
        #expect(environment != nil)
        #expect(environment == host.readyEnvironment)
    }
}
