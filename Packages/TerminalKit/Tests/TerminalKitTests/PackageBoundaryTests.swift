import Foundation
import Testing

/// TEMB plan §4 "Boundary guard": no TerminalKit package source imports or names Kite App code, so another macOS
/// app can embed the terminal. Reads every `.swift` file under `Packages/TerminalKit/Sources/`.
struct PackageBoundaryTests {
    /// Fewer files than this means the source folder was not found, not that the package is clean.
    static let minimumSourceFiles = 50

    /// `Packages/TerminalKit/Sources`, from this file's own path (`Tests/TerminalKitTests/<file>`).
    static var sourcesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources", isDirectory: true)
    }

    @Test func packageSourcesStayInsideTheBoundary() throws {
        let scanner = try PackageBoundaryScanner()
        let files = try Self.swiftFiles(under: Self.sourcesDirectory)
        #expect(
            files.count >= Self.minimumSourceFiles,
            "found only \(files.count) files in \(Self.sourcesDirectory.path)"
        )
        var violations: [PackageBoundaryScanner.Violation] = []
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            let name = String(file.path.dropFirst(Self.sourcesDirectory.path.count + 1))
            violations += scanner.violations(in: source, file: "Sources/" + name)
        }
        let report = violations.map(\.description).joined(separator: "\n")
        #expect(violations.isEmpty, "TerminalKit package boundary broken:\n\(report)")
    }

    @Test func flagsAnImportOutsideTheAllowlist() throws {
        let found = try PackageBoundaryScanner().violations(in: "import Foundation\nimport Cocoa\n", file: "A.swift")
        #expect(found == [.init(file: "A.swift", line: 2, rule: "import `Cocoa` is outside the allowlist")])
    }

    @Test func acceptsAllowedSubmodulesAndAttributedImports() throws {
        let source = "import Carbon.HIToolbox\n@preconcurrency import SwiftTerm\npublic import CoreKit\nimport os.log\n"
        #expect(try PackageBoundaryScanner().violations(in: source, file: "A.swift").isEmpty)
    }

    @Test func flagsAppSymbolsTokensBundleMainAndUserDefaults() throws {
        let source = """
        let a = AppEnvironment()
        let b = Layout.panelPadding
        let c = Palette .accent
        let d = Bundle.main.bundleIdentifier
        let e = UserDefaults.standard
        let f = "\\(SettingsKey.font)"
        """
        let lines = try PackageBoundaryScanner().violations(in: source, file: "A.swift").map(\.line)
        #expect(lines == [1, 2, 3, 4, 5, 6])
    }

    @Test func matchesWholeIdentifiersOnly() throws {
        let source = """
        let a = TerminalUILayout.gap
        let b = MyPalette.tint
        let c = Bundle.module
        let d = Bundle.mainExtra
        let e = KiteAppEnvironmentFake()
        let f = UserDefaultsLike()
        """
        #expect(try PackageBoundaryScanner().violations(in: source, file: "A.swift").isEmpty)
    }

    @Test func ignoresCommentsAndStringLiterals() throws {
        let source = #"""
        // Layout.terminalContentHorizontalPadding and UserDefaults
        /* outer /* nested Palette.x */ still a comment: Bundle.main */
        let a = "AppEnvironment \"Layout.x\""
        let b = #"raw "Palette.x" \(UserDefaults)"#
        let c = """
            SettingsKey import Cocoa
            """
        """#
        #expect(try PackageBoundaryScanner().violations(in: source, file: "A.swift").isEmpty)
    }

    @Test func keepsLineNumbersAcrossBlankedText() throws {
        let source = "/* one\ntwo */\nlet s = \"\"\"\nthree\n\"\"\"\nlet d = UserDefaults.standard\n"
        #expect(try PackageBoundaryScanner().violations(in: source, file: "A.swift").map(\.line) == [6])
    }

    private static func swiftFiles(under directory: URL) throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: directory.path])
        }
        return enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
            .sorted { $0.path < $1.path }
    }
}
