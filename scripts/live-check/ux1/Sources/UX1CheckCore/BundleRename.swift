import Foundation

/// The renamed-copy plan (docs/slp/README.md "Live checks" 1): bundle id, names and executable all changed, so neither
/// Launch Services nor System Events can confuse the copy with the user's Kite.
public enum BundleRename {
    public static let copyBundleID = "com.kite.app.agentcheck"
    public static let copyExecutable = "KiteAgentCheckUX1"
    /// The user's app: never touched, never addressed.
    public static let userBundleID = "com.kite.app"

    public struct Plan: Sendable, Equatable {
        public let oldExecutable: String
        /// The Info.plist keys to set, in order.
        public let values: [(key: String, value: String)]

        public static func == (lhs: Plan, rhs: Plan) -> Bool {
            lhs.oldExecutable == rhs.oldExecutable && lhs.values.map(\.key) == rhs.values.map(\.key)
                && lhs.values.map(\.value) == rhs.values.map(\.value)
        }
    }

    public enum RenameError: Error, Equatable, CustomStringConvertible {
        case noExecutable
        case notKite(String)
        case executableNotUnique(String)

        public var description: String {
            switch self {
            case .noExecutable: "the source Info.plist has no CFBundleExecutable"
            case let .notKite(id): "the source bundle id is \(id), expected \(BundleRename.userBundleID) or a Kite build"
            case let .executableNotUnique(name): "the copy's executable name \(name) is not unique"
            }
        }
    }

    /// Plans the rename from the source `Info.plist` values.
    public static func plan(source: [String: String]) throws(RenameError) -> Plan {
        guard let oldExe = source["CFBundleExecutable"], !oldExe.isEmpty else { throw .noExecutable }
        let id = source["CFBundleIdentifier"] ?? ""
        guard id.hasPrefix(userBundleID) else { throw .notKite(id) }
        guard oldExe != copyExecutable else { throw .executableNotUnique(copyExecutable) }
        return Plan(oldExecutable: oldExe, values: [
            ("CFBundleIdentifier", copyBundleID),
            ("CFBundleName", copyExecutable),
            ("CFBundleDisplayName", copyExecutable),
            ("CFBundleExecutable", copyExecutable),
        ])
    }

    /// Problems in the copy's `Info.plist` after the rename; empty = safe to launch.
    public static func problems(copy: [String: String], executableExists: Bool) -> [String] {
        var found: [String] = []
        if copy["CFBundleIdentifier"] !=
            copyBundleID
        {
            found.append("bundle id is \(copy["CFBundleIdentifier"] ?? "-")")
        }
        for key in ["CFBundleExecutable", "CFBundleName", "CFBundleDisplayName"] where copy[key] != copyExecutable {
            found.append("\(key) is \(copy[key] ?? "-")")
        }
        if !executableExists {
            found.append("Contents/MacOS/\(copyExecutable) is missing")
        }
        return found
    }
}
