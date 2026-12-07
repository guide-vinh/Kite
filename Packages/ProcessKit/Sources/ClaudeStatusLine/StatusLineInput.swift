import Foundation

/// What the recorder decodes of the JSON Claude Code gives a status line command: the two rate limit windows, and the
/// folder the session was started in (to find its settings files; never stored). No other field is declared.
struct StatusLineInput: Decodable, Sendable, Equatable {
    struct RateLimits: Decodable, Sendable, Equatable {
        let fiveHour: StatusLineLimit?
        let sevenDay: StatusLineLimit?

        enum CodingKeys: String, CodingKey, CaseIterable {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }
    }

    struct Workspace: Decodable, Sendable, Equatable {
        let projectDirectory: String?

        enum CodingKeys: String, CodingKey, CaseIterable {
            case projectDirectory = "project_dir"
        }
    }

    let rateLimits: RateLimits?
    let workspace: Workspace?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case rateLimits = "rate_limits"
        case workspace
    }
}
