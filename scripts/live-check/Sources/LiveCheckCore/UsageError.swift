import Foundation

/// A command line `kite-live-check` does not accept (exit 3).
public enum UsageError: Error, Sendable, Equatable, LocalizedError {
    case missingSubcommand
    case unknownSubcommand(String)
    case unknownOption(String, Subcommand)
    case missingValue(String)
    case missingOption(String, Subcommand)
    case repeatedOption(String)
    case unknownChecks([String])
    case emptyChecks
    case badAppearance(String)
    case badDefault(String)
    case badOpenPath(String)
    case badRound(String)
    case badEngine(String)
    case badMode(String)
    case badLaunchCount(String)

    public var errorDescription: String? {
        switch self {
        case .missingSubcommand: "no subcommand given"
        case let .unknownSubcommand(name): "unknown subcommand \(name)"
        case let .unknownOption(option, command): "\(command.rawValue) does not take \(option)"
        case let .missingValue(option): "\(option) needs a value"
        case let .missingOption(option, command): "\(command.rawValue) needs \(option)"
        case let .repeatedOption(option): "\(option) is given more than once"
        case let .unknownChecks(ids): "unknown check ids: \(ids.joined(separator: ", "))"
        case .emptyChecks: "--checks names no check"
        case let .badAppearance(value): "--appearance must be light or dark, not \(value)"
        case let .badDefault(detail): "--default: \(detail)"
        case let .badOpenPath(path): "--open takes a path relative to the fixtures folder (no /, ~, . or ..), not \(path)"
        case let .badMode(value): "--mode must be focus-safe, classic or background, not \(value)"
        case let .badLaunchCount(value): "--launches takes 1 to \(Limits.axSmokeMaxLaunches), not \(value)"
        case let .badEngine(value): "--engine must be kite or swiftterm, not \(value)"
        case let .badRound(value): "--round takes 1 to \(EvidenceRound.maxLength) ASCII letters or digits, not \(value)"
        }
    }
}
