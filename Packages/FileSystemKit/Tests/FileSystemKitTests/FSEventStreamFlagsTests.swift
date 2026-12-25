import CoreServices
@testable import FileSystemKit
import Testing

struct FSEventStreamFlagsTests {
    /// Without it macOS holds the first event after a quiet time back, up to 1.6 s on a busy machine (ADR 2026-12-26).
    @Test func theFirstEventAfterAQuietTimeIsNotDeferred() {
        let flag = FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer)
        #expect(FSEventStreamFactory.createFlags & flag == flag)
    }
}
