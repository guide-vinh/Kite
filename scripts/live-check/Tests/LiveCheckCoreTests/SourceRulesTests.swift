import Foundation
import Testing

/// Grep-style rules over the package's sources (not the tests): only `InputGate.swift` may send input, and the
/// CLAUDE.md §6 / brief LC1 forbidden patterns never appear.
struct SourceRulesTests {
    static let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources", isDirectory: true)

    static func swiftFiles() throws -> [(name: String, text: String)] {
        let enumerator = try #require(FileManager.default.enumerator(atPath: sources.path))
        var files: [(String, String)] = []
        while let relative = enumerator.nextObject() as? String {
            guard relative.hasSuffix(".swift") else { continue }
            let text = try String(contentsOf: sources.appendingPathComponent(relative), encoding: .utf8)
            files.append((relative, text))
        }
        return files
    }

    /// Lines without `//` comments (documentation may name the APIs).
    static func code(_ text: String) -> [String] {
        text.components(separatedBy: "\n").filter {
            !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//")
        }
    }

    @Test func sourcesAreFound() throws {
        let names = try Self.swiftFiles().map(\.name)
        #expect(names.contains("KiteLiveCheck/InputGate.swift"))
        #expect(names.count > 30)
    }

    @Test func onlyInputGateSendsInput() throws {
        let inputAPIs = [
            ".post(tap:", ".postToPid(", ".postToPSN(", "CGEventPost", "AXUIElementPerformAction",
            "AXUIElementSetAttributeValue", "CGWarpMouseCursorPosition", "CGDisplayMoveCursor",
        ]
        for file in try Self.swiftFiles() where file.name != "KiteLiveCheck/InputGate.swift" {
            for line in Self.code(file.text) {
                for api in inputAPIs {
                    #expect(!line.contains(api), "\(file.name) sends input: \(line)")
                }
            }
        }
    }

    /// Brief LC1-p2: the copy is activated only by the bounded focus regain (and by the launch configuration).
    @Test func onlyFocusRegainerActivates() throws {
        let activationAPIs = [".activate(", "activateIgnoringOtherApps", "NSApp.activate", ".unhide("]
        for file in try Self.swiftFiles() where file.name != "KiteLiveCheck/FocusRegainer.swift" {
            for line in Self.code(file.text) {
                for api in activationAPIs {
                    #expect(!line.contains(api), "\(file.name) activates an app: \(line)")
                }
            }
        }
    }

    /// HARNESSSTUCK (TESTFOCUS boundary): the hosted re-activation needs a `HostedRunner`; the run asks for one in one
    /// place only, from the real environment and in classic mode, and nothing else reads the hosted flag.
    @Test func onlyTheRunDetectsTheHostedRunner() throws {
        var callers: [String] = []
        for file in try Self.swiftFiles() where file.name != "LiveCheckCore/HostedRunner.swift" {
            let code = Self.code(file.text)
            if code.contains(where: { $0.contains("HostedRunner.detect(") }) {
                callers.append(file.name)
            }
            #expect(!code.contains { $0.contains("KITE_LIVE_CHECK_HOSTED") }, "\(file.name) reads the hosted flag")
        }
        #expect(callers == ["KiteLiveCheck/LiveRun.swift"])
        let run = try #require(try Self.swiftFiles().first { $0.name == "KiteLiveCheck/LiveRun.swift" })
        #expect(run.text.contains("let environment = ProcessInfo.processInfo.environment"))
        #expect(run.text.contains("command.mode == .classic ? HostedRunner.detect(environment: environment)"))
    }

    @Test func forbiddenPatternsAreAbsent() throws {
        let forbidden = [
            "print(", "try!", "as! ", "fatalError", "/Users/", "/opt/homebrew", "/usr/local", "pkill", "killall",
            "NSPasteboard", "pbcopy", "pbpaste", "static let shared", "static var shared", "UserDefaults.standard",
            "System Events", "osascript", "\"open\"", "launchApplication", "~/Applications",
        ]
        for file in try Self.swiftFiles() {
            for line in Self.code(file.text) {
                for pattern in forbidden {
                    #expect(!line.contains(pattern), "\(file.name): \(pattern) in \(line)")
                }
            }
        }
    }

    @Test func filesStayShort() throws {
        for file in try Self.swiftFiles() {
            #expect(file.text.components(separatedBy: "\n").count <= 300, "\(file.name) is over 300 lines")
        }
    }

    /// LIVEFREE: only `CopyHookClient` posts to the copy's command channel, and only `InputGate` makes one.
    @Test func onlyTheHookClientPostsCommandsAndOnlyTheGateUsesIt() throws {
        for file in try Self.swiftFiles() {
            for line in Self.code(file.text) {
                if line.contains("postNotificationName") {
                    #expect(file.name == "KiteLiveCheck/CopyHookClient.swift", "\(file.name): \(line)")
                }
                if line.contains("CopyHookClient(") {
                    #expect(file.name == "KiteLiveCheck/InputGate.swift", "\(file.name): \(line)")
                }
            }
        }
    }
}
