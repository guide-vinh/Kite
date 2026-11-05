@testable import TerminalKit
import Testing

/// The writer's FIFO keeps byte order across appends, partial removals and compaction.
struct PTYPendingInputTests {
    @Test func keepsOrderAcrossPartialRemovalsAndCompaction() {
        var pending = PTYPendingInput()
        var expected: [UInt8] = []
        for value in UInt8(0) ..< 50 {
            let chunk = [UInt8](repeating: value, count: Int(value) + 1)
            pending.append(chunk)
            expected += chunk
            let removed = Int(value) / 2
            pending.removeFirst(removed)
            expected.removeFirst(removed)
            #expect(pending.count == expected.count)
            #expect(pending.withBytes { Array($0) } == expected)
        }
    }

    @Test func removingMoreThanPendingEmptiesIt() {
        var pending = PTYPendingInput()
        pending.append([1, 2, 3])
        pending.removeFirst(10)
        #expect(pending.isEmpty)
        pending.append([4])
        #expect(pending.withBytes { Array($0) } == [4])
    }
}
