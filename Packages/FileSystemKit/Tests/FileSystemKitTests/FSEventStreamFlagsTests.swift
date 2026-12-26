import CoreServices
@testable import FileSystemKit
import Testing

struct FSEventStreamFlagsTests {
    /// Without it the first event after a quiet time is held back in this process for the latency (ADR 2026-12-26).
    @Test func theFirstEventAfterAQuietTimeIsNotDeferred() {
        let flag = FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer)
        #expect(FSEventStreamFactory.createFlags & flag == flag)
    }
}
