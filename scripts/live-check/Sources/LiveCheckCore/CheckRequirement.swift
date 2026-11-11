import Foundation

/// Whether a check can be scripted at all.
public enum CheckRequirement: Sendable, Equatable {
    case automated
    /// Only a person can judge it (the reason says why); the run reports it as "needs a person", never fakes it.
    case needsPerson(String)
}
