import Testing

/// THROWAWAY (CIGREEN proof, never merged): one test that fails on purpose, to show the hosted gate job stays green and
/// lists it in build/gate-result/failures.txt.
struct CigreenDeliberateFailureTests {
    @Test func cigreenFailsOnPurpose() {
        #expect(1 + 1 == 3, "CIGREEN: a deliberate failure")
    }
}
