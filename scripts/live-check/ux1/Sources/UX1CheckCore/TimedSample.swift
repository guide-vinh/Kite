import Foundation

/// One timed click: milliseconds from the click to the result (nil = no result within the timeout) and the cost of
/// one evaluation of the AX probe that watched for it (the time's resolution).
public struct TimedSample: Sendable, Equatable {
    public let millis: Double?
    public let probeCost: Double

    public init(millis: Double?, probeCost: Double) {
        self.millis = millis
        self.probeCost = probeCost
    }
}
