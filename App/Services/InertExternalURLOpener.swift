import CoreKit
import Foundation

/// `ExternalURLOpening` for the hosted test app (`AppEnvironment` under test): refuses every URL, so no hosted test
/// can open a browser or mail app through the composition root.
struct InertExternalURLOpener: ExternalURLOpening {
    @MainActor
    @discardableResult
    func open(_: URL) -> Bool {
        false
    }
}
