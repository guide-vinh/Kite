import CoreKit
import Foundation

/// Answers every lookup with one fixed result.
struct StubExecutableLocator: ExecutableLocating {
    let result: URL?

    func locate(_: String, in _: ShellEnvironment) -> URL? {
        result
    }
}
