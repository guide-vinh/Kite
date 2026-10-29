import CoreKit
import Foundation
import Testing

struct ProcessResultTests {
    @Test(arguments: [
        (ProcessExitStatus.exited(0), true),
        (ProcessExitStatus.exited(1), false),
        (ProcessExitStatus.signaled(15), false),
        (ProcessExitStatus.signaled(0), false),
    ])
    func succeededOnlyForExitZero(status: ProcessExitStatus, expected: Bool) {
        let result = ProcessResult(status: status, standardOutput: Data(), standardError: Data())
        #expect(result.succeeded == expected)
    }

    @Test func keepsOutputs() {
        let result = ProcessResult(status: .exited(0), standardOutput: Data([1]), standardError: Data([2, 3]))
        #expect(result.standardOutput == Data([1]))
        #expect(result.standardError == Data([2, 3]))
    }
}
