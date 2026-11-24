import Foundation

/// The TerminalKit package boundary (TEMB plan §4): what package sources may import and name, so another macOS app
/// can embed the terminal without Kite's App code. Scans Swift source with comments and strings blanked.
struct PackageBoundaryScanner {
    struct Violation: Equatable, CustomStringConvertible {
        let file: String
        let line: Int
        let rule: String

        var description: String {
            "\(file):\(line): \(rule)"
        }
    }

    /// Modules a package source may import. A submodule (`Carbon.HIToolbox`) counts as its top module.
    static let allowedImports: Set<String> = [
        "Foundation", "AppKit", "SwiftUI", "Observation", "os", "Darwin", "Dispatch", "Carbon", "CoreGraphics",
        "CoreText", "IOSurface", "CryptoKit", "UniformTypeIdentifiers", "CoreKit", "SwiftTerm", "TerminalCore",
        "PTYSpawnSupport", "TerminalKit", "TerminalUI",
    ]

    /// App-only identifiers, matched as whole identifiers.
    static let appSymbols = [
        "AppEnvironment", "WorkspaceViewModel", "AppearanceSettingsViewModel", "ShortcutRegistry", "SettingsKey",
    ]

    /// App design-token namespaces, matched as a whole identifier followed by `.` (`TerminalUILayout.` passes).
    static let appTokenNamespaces = ["Layout", "Palette"]

    private static let importPattern = #"^\s*(?:@[A-Za-z_]+(?:\([^)]*\))?\s+)*"#
        + #"(?:(?:public|package|internal|fileprivate|private)\s+)?import\s+"#
        + #"(?:(?:typealias|struct|class|enum|protocol|let|var|func)\s+)?([A-Za-z_][A-Za-z0-9_]*)"#

    private let rules: [(rule: String, regex: NSRegularExpression)]
    private let importRegex: NSRegularExpression

    init() throws {
        importRegex = try NSRegularExpression(pattern: Self.importPattern)
        var rules: [(rule: String, regex: NSRegularExpression)] = []
        for symbol in Self.appSymbols {
            try rules.append(("App symbol `\(symbol)`", Self.identifierRegex(symbol)))
        }
        for namespace in Self.appTokenNamespaces {
            try rules.append(("App design token `\(namespace).`", Self.identifierRegex(namespace, suffix: #"\s*\."#)))
        }
        try rules.append((
            "`Bundle.main` (the host's bundle comes from the host)",
            Self.identifierRegex("Bundle", suffix: #"\s*\.\s*main(?![A-Za-z0-9_])"#)
        ))
        try rules.append(("`UserDefaults` (settings come from the host)", Self.identifierRegex("UserDefaults")))
        self.rules = rules
    }

    /// Violations in one source file. `file` is the name used in each message.
    func violations(in source: String, file: String) -> [Violation] {
        let lines = SwiftSourceStripper.strip(source).split(
            omittingEmptySubsequences: false,
            whereSeparator: \.isNewline
        )
        var found: [Violation] = []
        for (offset, line) in lines.enumerated() {
            let text = String(line)
            let range = NSRange(text.startIndex..., in: text)
            if let module = importedModule(text, range: range), !Self.allowedImports.contains(module) {
                found.append(Violation(
                    file: file,
                    line: offset + 1,
                    rule: "import `\(module)` is outside the allowlist"
                ))
            }
            for (rule, regex) in rules where regex.firstMatch(in: text, range: range) != nil {
                found.append(Violation(file: file, line: offset + 1, rule: rule))
            }
        }
        return found
    }

    private func importedModule(_ text: String, range: NSRange) -> String? {
        guard let match = importRegex.firstMatch(in: text, range: range),
              let moduleRange = Range(match.range(at: 1), in: text)
        else { return nil }
        return String(text[moduleRange])
    }

    private static func identifierRegex(_ name: String, suffix: String = "(?![A-Za-z0-9_])") throws
        -> NSRegularExpression
    {
        try NSRegularExpression(pattern: "(?<![A-Za-z0-9_])" + name + suffix)
    }
}
