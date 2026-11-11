import AppKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// SwiftTerm engine, brief 49 P3: a ⌘-clicked `file` link (OSC 8 or SwiftTerm-detected) is routed as on the Kite
/// engine: inside the project to the file handler's editor call with the fragment line, outside revealed, another
/// host ignored; `http(s)` still goes to the link opener only; a plain click does nothing. Temp folder; spies only.
@MainActor
final class TerminalDelegateProxyFileLinkTests {
    let root: URL
    let project: URL
    let projectFile: URL
    let outsideFile: URL
    let opener = SpyLinkOpener()
    let files = SpyLinkHandler()

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory()
        project = root.appending(path: "project", directoryHint: .isDirectory)
        projectFile = project.appending(path: "src/main.swift")
        outsideFile = root.appending(path: "outside/notes.txt")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: outsideFile.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data("a".utf8).write(to: projectFile)
        try Data("b".utf8).write(to: outsideFile)
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func request(_ link: String, modifiers: NSEvent.ModifierFlags = .command) throws {
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseUp, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 0
        ))
        let proxy = TerminalDelegateProxy(
            target: SpyTerminalDelegate(), linkOpener: opener, logger: TerminalTestSupport.logger,
            fileLinkHandler: files, projectRoot: project.path(percentEncoded: false), localHostNames: [],
            currentEvent: { event }
        )
        proxy.requestOpenLink(source: TerminalView(frame: .zero), link: link, params: [:])
    }

    @Test func projectFileOpensInTheEditorAtTheFragmentLine() throws {
        try request(projectFile.absoluteString + "#L5:2")
        #expect(files.calls == [.openInEditor(
            projectFile.resolvingSymlinksInPath(),
            TerminalFileLine(line: 5, column: 2)
        )])
        #expect(opener.opened.isEmpty)
    }

    @Test func upperCaseSchemeIsAFileLinkToo() throws {
        let uri = "FILE://" + projectFile.absoluteString.dropFirst("file://".count)
        try request(uri)
        #expect(files.calls == [.openInEditor(projectFile.resolvingSymlinksInPath(), nil)])
    }

    @Test func fileOutsideTheProjectIsRevealed() throws {
        try request(outsideFile.absoluteString)
        #expect(files.calls == [.revealInFinder(outsideFile.resolvingSymlinksInPath())])
        #expect(opener.opened.isEmpty)
    }

    @Test func fileOnAnotherHostIsIgnored() throws {
        try request("file://other-host.example/etc/hosts")
        #expect(files.calls.isEmpty)
        #expect(opener.opened.isEmpty)
    }

    @Test func plainClickOnAFileLinkDoesNothing() throws {
        try request(projectFile.absoluteString, modifiers: [])
        #expect(files.calls.isEmpty)
    }

    @Test func webLinksStillGoToTheOpenerOnly() throws {
        try request("https://example.com/docs")
        #expect(try opener.opened == [#require(URL(string: "https://example.com/docs"))])
        #expect(files.calls.isEmpty)
    }
}
