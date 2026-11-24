import Foundation
@testable import Kite
import os
import Testing

/// Step 52, `FileManagerHubTemplateWriter` in a temporary folder: it writes every missing file in its place, never
/// overwrites an existing one, and says when the bundle lacks a file.
struct HubTemplateWriterTests {
    private let root: URL
    private let hub: URL
    private let source: URL
    private let logger = Logger(subsystem: "kite.tests", category: "HubTemplateWriterTests")

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "HubTemplateWriterTests-\(UUID().uuidString)")
        hub = root.appending(path: "Hub", directoryHint: .isDirectory)
        source = root.appending(path: "Template", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: hub, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for file in HubTemplateFile.allCases {
            try Data("template \(file.resourceName)".utf8).write(to: source.appending(path: file.resourceName))
        }
    }

    private func contents(_ path: String) throws -> String {
        try String(contentsOf: hub.appending(path: path), encoding: .utf8)
    }

    private func cleanUp() {
        try? FileManager.default.removeItem(at: root) // Best effort: a leftover temp folder fails nothing.
    }

    @Test func anEmptyFolderNeedsSetupAndGetsEveryFile() async throws {
        defer { cleanUp() }
        let writer = FileManagerHubTemplateWriter(templateFolder: source, logger: logger)
        #expect(await writer.needsSetup(hub))
        let written = try await writer.writeTemplate(into: hub)
        #expect(written == HubTemplateFile.writeOrder.map(\.destinationPath))
        #expect(written.last == "CLAUDE.md", "CLAUDE.md, the set-up mark, comes last")
        #expect(try contents(".claude/skills/agent-tong/SKILL.md") == "template SKILL.md")
        #expect(try contents(".claude/settings.json") == "template settings.json")
        #expect(await !writer.needsSetup(hub))
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: hub.path(percentEncoded: false))
            .filter { $0.hasPrefix(".kite-template-") }
        #expect(leftovers.isEmpty)
    }

    @Test func existingFilesAreKept() async throws {
        defer { cleanUp() }
        try Data("mine".utf8).write(to: hub.appending(path: "README.md"))
        try FileManager.default.createDirectory(
            at: hub.appending(path: ".claude", directoryHint: .isDirectory), withIntermediateDirectories: true
        )
        try Data("{}".utf8).write(to: hub.appending(path: ".claude/settings.json"))
        let writer = FileManagerHubTemplateWriter(templateFolder: source, logger: logger)
        let written = try await writer.writeTemplate(into: hub)
        #expect(!written.contains("README.md"))
        #expect(!written.contains(".claude/settings.json"))
        #expect(written.contains("CLAUDE.md"))
        #expect(try contents("README.md") == "mine")
        #expect(try contents(".claude/settings.json") == "{}")
    }

    @Test func aMissingResourceIsAnError() async throws {
        defer { cleanUp() }
        try FileManager.default.removeItem(at: source.appending(path: "ledger.md"))
        let writer = FileManagerHubTemplateWriter(templateFolder: source, logger: logger)
        await #expect(throws: HubTemplateError.resourceMissing(name: "ledger.md")) {
            try await writer.writeTemplate(into: hub)
        }
        // Review 52 #2: every file is read before the first write, so nothing is half set up and it is asked again.
        #expect(try FileManager.default.contentsOfDirectory(atPath: hub.path(percentEncoded: false)).isEmpty)
        #expect(await writer.needsSetup(hub))
    }

    /// A dangling symbolic link at a destination counts as an existing file: kept, never written through.
    @Test func aDanglingLinkIsKept() async throws {
        defer { cleanUp() }
        let link = hub.appending(path: "README.md")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root.appending(path: "nowhere"))
        let writer = FileManagerHubTemplateWriter(templateFolder: source, logger: logger)
        let written = try await writer.writeTemplate(into: hub)
        #expect(!written.contains("README.md"))
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "nowhere").path(percentEncoded: false)))
    }

    @Test func anUnwritableFolderIsAnError() async throws {
        defer { cleanUp() }
        let file = root.appending(path: "NotAFolder")
        try Data("x".utf8).write(to: file)
        let writer = FileManagerHubTemplateWriter(templateFolder: source, logger: logger)
        let first = try #require(HubTemplateFile.writeOrder.first)
        let expected = HubTemplateError.writeFailed(path: first.destination(in: file).path(percentEncoded: false))
        await #expect(throws: expected) {
            try await writer.writeTemplate(into: file)
        }
    }

    @Test func theErrorsReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        for key in ["error.coordinator.resourceMissing", "error.coordinator.writeFailed"] {
            let en = english.localizedString(forKey: key, value: nil, table: nil)
            let vi = vietnamese.localizedString(forKey: key, value: nil, table: nil)
            #expect(en != key && vi != key && en != vi, "\(key)")
        }
    }
}
