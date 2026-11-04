import Foundation

/// What `UTF8StreamDecoder.decode(_:)` produced for one byte, in output order: first `replacementCount` U+FFFD
/// (one for an ill-formed subsequence the byte cut short, one more if the byte cannot start a sequence itself),
/// then an optional complete scalar.
public struct UTF8DecodeResult: Sendable, Equatable {
    /// How many U+FFFD to emit before `scalar` (0, 1 or 2).
    public var replacementCount: Int
    /// A complete scalar, or `nil` when the byte only started or continued a sequence (or was itself ill-formed).
    public var scalar: Unicode.Scalar?

    public init(replacementCount: Int = 0, scalar: Unicode.Scalar? = nil) {
        self.replacementCount = replacementCount
        self.scalar = scalar
    }
}
