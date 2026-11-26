import Foundation

/// A path a check needs (relative to the main checkout) and the honest reason reported when it is absent.
public struct CheckPrerequisite: Sendable, Equatable {
    public let relativePath: String
    public let missingReason: String

    public init(relativePath: String, missingReason: String) {
        self.relativePath = relativePath
        self.missingReason = missingReason
    }
}
