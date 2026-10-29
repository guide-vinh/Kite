import CoreKit
import Foundation

/// Returns a fixed location (or `nil`) for every name.
struct FakeExecutableLocator: ExecutableLocating {
    let location: URL?

    func locate(_: String, in _: ShellEnvironment) -> URL? {
        location
    }
}
