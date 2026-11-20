import Foundation

/// What a manifest file looked like at a moment (step 47): a change of either value means the file changed.
struct RunManifestStamp: Sendable, Equatable {
    let modified: Date?
    let size: Int?
}
