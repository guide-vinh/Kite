import Darwin
@testable import TerminalKit
import Testing

/// ADR 0031 D2 update: the master open is retried once when it reports `EAGAIN`, never for another error.
struct PTYMasterOpenRetryTests {
    @Test func masterOpenRetriesOnceOnEAGAIN() throws {
        let opener = PTYScriptedOpener(failures: [EAGAIN])
        let master = try PTYMasterDevice(open: opener.open)
        defer { master.close() }
        #expect(opener.callCount == 2)
        #expect(isatty(master.descriptor) == 1)
    }

    @Test func masterOpenThrowsAfterSecondEAGAIN() {
        let opener = PTYScriptedOpener(failures: [EAGAIN, EAGAIN])
        #expect(throws: PTYError.callFailed(call: "posix_openpt", code: EAGAIN)) {
            _ = try PTYMasterDevice(open: opener.open)
        }
        #expect(opener.callCount == 2)
    }

    @Test func masterOpenDoesNotRetryOtherErrors() {
        let opener = PTYScriptedOpener(failures: [EMFILE])
        #expect(throws: PTYError.callFailed(call: "posix_openpt", code: EMFILE)) {
            _ = try PTYMasterDevice(open: opener.open)
        }
        #expect(opener.callCount == 1)
    }
}
