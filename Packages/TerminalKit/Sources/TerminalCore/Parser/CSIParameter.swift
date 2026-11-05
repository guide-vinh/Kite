import Foundation

/// One parameter of a CSI or DCS sequence, with its colon-separated sub-parameters (ECMA-48 §5.4.2).
public struct CSIParameter: Sendable, Equatable {
    /// The parameter value; `nil` means empty (the default value applies).
    public var value: Int?
    /// The values after `:`, in order; `nil` means an empty sub-parameter.
    public var subParameters: [Int?]

    public init(value: Int?, subParameters: [Int?] = []) {
        self.value = value
        self.subParameters = subParameters
    }
}
