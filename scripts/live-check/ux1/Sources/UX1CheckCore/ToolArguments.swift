import Foundation

/// The tool's command line (run.sh passes the paths it computed from the repository).
public enum ToolArguments: Sendable, Equatable {
    case selfTest
    case dryRun(Paths)
    case live(Paths)

    public struct Paths: Sendable, Equatable {
        public let app: String
        public let goFile: String
        public let evidence: String

        public init(app: String, goFile: String, evidence: String) {
            self.app = app
            self.goFile = goFile
            self.evidence = evidence
        }
    }

    public static let usage = """
    usage: kite-ux1-check --self-test
           kite-ux1-check --dry-run --app <Kite.app> --go <repo>/build/live-check/UX1.go --evidence <folder>
           kite-ux1-check --live    --app <Kite.app> --go <repo>/build/live-check/UX1.go --evidence <folder>
    """

    public static func parse(_ arguments: [String]) -> ToolArguments? {
        guard let mode = arguments.first else { return nil }
        if mode == "--self-test" {
            return arguments.count == 1 ? .selfTest : nil
        }
        guard mode == "--dry-run" || mode == "--live" else { return nil }
        var values: [String: String] = [:]
        var rest = arguments.dropFirst()
        while let key = rest.first {
            rest = rest.dropFirst()
            guard ["--app", "--go", "--evidence"].contains(key), let value = rest.first, !value.hasPrefix("--") else {
                return nil
            }
            values[key] = value
            rest = rest.dropFirst()
        }
        guard let app = values["--app"], let go = values["--go"],
              let evidence = values["--evidence"] else { return nil }
        let paths = Paths(app: app, goFile: go, evidence: evidence)
        return mode == "--live" ? .live(paths) : .dryRun(paths)
    }

    /// An argument-domain value holding JSON data, as the app's `UserDefaultsSettingsStore` reads it
    /// (`data(forKey:)` + `JSONDecoder`): `-key <hex>` is an old-style plist data literal, valid for this launch only.
    public static func settingData(json: String) -> String {
        "<" + Data(json.utf8).map { String(format: "%02x", $0) }.joined() + ">"
    }

    /// Pre-accepts the Terms & Conditions for the launch (TERMS, `AppSettings.acceptedTermsVersion`): every version up
    /// to this one counts as accepted, so no launch waits on the dialog.
    public static let termsAccepted = ["-terms.acceptedVersion", settingData(json: "1000000")]

    /// S2's launch arguments: projects open in a new window (`AppSettings.projectOpenTarget`, "projects.openTarget").
    public static let newWindowSetting = ["-projects.openTarget", settingData(json: "\"newWindow\"")]
}
