import Carbon.HIToolbox
import CoreKit
@testable import TerminalKit
import Testing

/// FR-TERM-88: the real wrapper turns macOS Secure Event Input on and off again, and the test leaves it as it found it
/// (off, unless another app had it on before the test began).
@MainActor
struct SystemSecureEventInputTests {
    @Test func enableThenDisableLeavesSecureInputAsItWas() {
        let before = IsSecureEventInputEnabled()
        let input = SystemSecureEventInput(logger: TerminalTestSupport.logger)
        input.enable()
        #expect(input.isEnabled)
        input.disable()
        #expect(IsSecureEventInputEnabled() == before)
        #expect(input.isEnabled == before)
    }
}
