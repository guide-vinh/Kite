@testable import Kite
import Testing

/// What a Dock click does (FR-PRJ-13), as a pure decision.
struct AppReopenActionTests {
    private let first = ProjectWindowID()
    private let second = ProjectWindowID()

    private func action(_ situation: AppReopenAction.Situation) -> AppReopenAction {
        .action(for: situation)
    }

    @Test func aWindowOnScreenIsKeptAlsoWithAnotherMinimized() {
        #expect(action(.init(windows: [first, second], hasLastClosed: true)) == .keep(first))
        #expect(action(.init(windows: [first, second], minimized: [first], hasLastClosed: true)) == .keep(second))
    }

    @Test func withAllMinimizedTheOneUsedLastIsRestored() {
        let situation = AppReopenAction.Situation(
            windows: [second, first], minimized: [first, second], hasLastClosed: true
        )
        #expect(action(situation) == .restore(second))
    }

    @Test func withNoWindowTheOneClosedLastComesBackElseWelcome() {
        #expect(action(.init(hasLastClosed: true)) == .reopenLastClosed)
        #expect(action(.init()) == .showWelcome)
    }

    @Test func aWindowAboutToAppearIsWaitedFor() {
        #expect(action(.init(isOpeningWindow: true, hasLastClosed: true)) == .keep(nil))
        #expect(action(.init(windows: [first], minimized: [first], isOpeningWindow: true)) == .keep(nil))
    }

    @Test func beforeTheTermsAndTheRestoreKiteOpensNothing() {
        #expect(action(.init(isReady: false, hasLastClosed: true)) == .leaveToSystem)
        #expect(action(.init(isReady: false, windows: [first], minimized: [first])) == .leaveToSystem)
    }
}
