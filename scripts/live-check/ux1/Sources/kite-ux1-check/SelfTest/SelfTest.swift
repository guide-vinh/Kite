import Foundation

/// `--self-test`: the pure parts' tests, runnable with no app, no permission, no input and no file written. A tiny
/// harness (no XCTest / Swift Testing runtime needed, so it runs from the built binary alone).
enum SelfTest {
    struct Case: Sendable {
        let name: String
        let body: @Sendable (inout [String]) -> Void
    }

    static var cases: [Case] {
        SelfTestGates.cases + SelfTestRules.cases + SelfTestFinders.cases + SelfTestPlan.cases
    }

    static func run() -> Int32 {
        var failed = 0
        for test in cases {
            var failures: [String] = []
            test.body(&failures)
            if failures.isEmpty {
                print("ok    \(test.name)")
            } else {
                failed += 1
                print("FAIL  \(test.name): " + failures.joined(separator: "; "))
            }
        }
        print("self-test: \(cases.count - failed) passed, \(failed) failed, \(cases.count) cases")
        return failed == 0 ? 0 : 1
    }
}

/// Records a failure when `condition` is false.
func expect(_ condition: Bool, _ message: @autoclosure () -> String, _ failures: inout [String]) {
    if !condition {
        failures.append(message())
    }
}
