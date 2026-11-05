@testable import CoreKit
import Foundation
import Testing

struct TerminalConfigurationTests {
    private static let environment = ShellEnvironment(shell: nil, variables: ["A": "1"], source: .loginShell)
    private static let directory = FileManager.default.temporaryDirectory

    @Test func overridesDefaultToEmpty() {
        let configuration = TerminalConfiguration(
            workingDirectory: Self.directory,
            shellEnvironment: Self.environment,
            fontName: "font-name",
            fontSize: 12
        )
        #expect(configuration.environmentOverrides.isEmpty)
        #expect(configuration.fontName == "font-name")
        #expect(configuration.fontSize == 12)
        #expect(configuration.projectRoot == nil)
    }

    @Test func projectRootIsKeptAndCompared() {
        let root = Self.directory.appending(path: "project", directoryHint: .isDirectory)
        let withRoot = TerminalConfiguration(
            workingDirectory: Self.directory, shellEnvironment: Self.environment, fontName: "font-name", fontSize: 12,
            projectRoot: root
        )
        let withoutRoot = TerminalConfiguration(
            workingDirectory: Self.directory, shellEnvironment: Self.environment, fontName: "font-name", fontSize: 12
        )
        #expect(withRoot.projectRoot == root)
        #expect(withRoot != withoutRoot)
    }

    @Test func equatableComparesEveryField() {
        let base = TerminalConfiguration(
            workingDirectory: Self.directory,
            shellEnvironment: Self.environment,
            fontName: "font-name",
            fontSize: 12,
            environmentOverrides: ["B": "2"]
        )
        let same = TerminalConfiguration(
            workingDirectory: Self.directory,
            shellEnvironment: Self.environment,
            fontName: "font-name",
            fontSize: 12,
            environmentOverrides: ["B": "2"]
        )
        let otherOverrides = TerminalConfiguration(
            workingDirectory: Self.directory,
            shellEnvironment: Self.environment,
            fontName: "font-name",
            fontSize: 12,
            environmentOverrides: ["B": "3"]
        )
        #expect(base == same)
        #expect(base != otherOverrides)
        #expect(TerminalExitStatus.exited(1) != .signaled(1))
        #expect(TerminalExitStatus.unknown == .unknown)
    }
}
