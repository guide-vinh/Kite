import Foundation

/// Which screen the copy's windows go to (SECONDSCREEN), from `KITE_LIVE_CHECK_SCREEN`: `main`, `secondary` (the
/// default: the largest screen that is not the main one, the main one when there is no other) or a 0-based index
/// into the system's screen list (`NSScreen.screens`).
public enum ScreenChoice: Sendable, Equatable {
    case main
    case secondary
    case index(Int)

    /// The environment variable a run sets to choose.
    public static let environmentKey = "KITE_LIVE_CHECK_SCREEN"

    /// The choice in `environment`: `.secondary` when unset or empty, `nil` for a value that is none of the three.
    public static func parse(environment: [String: String]) -> ScreenChoice? {
        let raw = environment[environmentKey]?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        switch raw {
        case "", "secondary":
            return .secondary
        case "main":
            return .main
        default:
            guard let index = Int(raw), index >= 0 else { return nil }
            return .index(index)
        }
    }
}
