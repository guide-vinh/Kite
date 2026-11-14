import AppKit
import CoreKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// SwiftTerm engine, brief 49 P3 (FR-TERM-26): a ⌘-click on a printed `path:line[:col]` in the hosted view reads the
/// logical line from SwiftTerm's buffer, resolves the path (no shell runs, so against the project root) and hands an
/// editor link with line and column to the injected opener; outside the project the fake workspace reveals it. A
/// plain click, a drag off the cell and an OSC 8 cell do nothing here. No shell is started; nothing real opens.
@MainActor
final class SwiftTermPathLinkTests {
    private static let viewSize = NSSize(width: 640, height: 200)

    let root: URL
    let project: URL
    let workspace = FakeWorkspace()
    private(set) var opened: [TerminalEditorLink] = []

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory()
        project = root.appending(path: "project", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appending(path: "outside"), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try Data("b".utf8).write(to: root.appending(path: "outside/notes.txt"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private struct Hosted {
        let session: SwiftTermSession
        let view: KiteTerminalView
        let window: NSWindow
    }

    /// An isolated configuration with `project` as its root.
    private func configuration() throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: root, shell: TerminalTestSupport.systemShell()
        )
        return TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            theme: base.theme, projectRoot: project
        )
    }

    /// A session with `project` as its root, hosted in a never-shown window, with `text` printed.
    private func hosted(_ text: String) throws -> Hosted {
        let session = try SwiftTermSession(
            configuration: configuration(), logger: TerminalTestSupport.logger, locale: Locale(identifier: "en_US"),
            localeAvailability: .live(), linkOpener: SpyLinkOpener(),
            foregroundInspector: LibprocForegroundProcessInspector(),
            openFileInEditor: { [weak self] link in self?.opened.append(link) }, linkWorkspace: workspace
        )
        let view = try #require(session.terminalView as? KiteTerminalView)
        ScrollerStylePin.pin(view)
        let window = FixedScaleWindow(scale: 2, size: Self.viewSize)
        view.setFrameSize(Self.viewSize)
        window.contentView?.addSubview(view)
        view.feed(text: text)
        return Hosted(session: session, view: view, window: window)
    }

    /// Mouse events at the middle of cell (`column`, `row`) of the visible grid.
    private func event(
        _ type: NSEvent.EventType, column: Int, row: Int, in hosted: Hosted, modifiers: NSEvent.ModifierFlags
    ) throws -> NSEvent {
        let view = hosted.view
        let terminal = view.getTerminal()
        let size = view.getOptimalFrameSize().size
        let cellWidth = size.width / CGFloat(terminal.cols)
        let cellHeight = size.height / CGFloat(terminal.rows)
        let point = CGPoint(
            x: (CGFloat(column) + 0.5) * cellWidth, y: view.frame.height - (CGFloat(row) + 0.5) * cellHeight
        )
        return try #require(NSEvent.mouseEvent(
            with: type, location: view.convert(point, to: nil), modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: hosted.window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private func click(
        _ hosted: Hosted, column: Int, row: Int = 0, releaseColumn: Int? = nil,
        modifiers: NSEvent.ModifierFlags = .command
    ) async throws {
        try hosted.view.mouseDown(with: event(
            .leftMouseDown,
            column: column,
            row: row,
            in: hosted,
            modifiers: modifiers
        ))
        try hosted.view.mouseUp(with: event(
            .leftMouseUp, column: releaseColumn ?? column, row: row, in: hosted, modifiers: modifiers
        ))
        await hosted.session.delegateProxy.pathLinkTask?.value
    }

    private var projectFile: URL {
        project.appending(path: "src/a.swift").resolvingSymlinksInPath()
    }

    @Test func commandClickOnAPathOpensTheEditorAtLineAndColumn() async throws {
        let hosted = try hosted("error: src/a.swift:3:2: boom\r\n")
        try await click(hosted, column: 10)
        #expect(opened == [TerminalEditorLink(
            fileURL: projectFile, line: TerminalFileLine(line: 3, column: 2), projectRoot: project
        )])
        #expect(workspace.revealed.isEmpty)
    }

    @Test func pathOnAWrappedLineIsFound() async throws {
        // "src" ends row 0, "/a.swift:12" starts row 1.
        let hosted = try hosted("")
        let padding = String(repeating: "x", count: hosted.view.getTerminal().cols - 4)
        hosted.view.feed(text: padding + " src/a.swift:12\r\n")
        try await click(hosted, column: 3, row: 1)
        #expect(opened.map(\.line) == [TerminalFileLine(line: 12)])
    }

    @Test func pathOutsideTheProjectIsRevealed() async throws {
        let outside = root.appending(path: "outside/notes.txt")
        let hosted = try hosted(outside.path(percentEncoded: false) + ":4\r\n")
        try await click(hosted, column: 2)
        #expect(opened.isEmpty)
        #expect(workspace.revealed == [[outside.resolvingSymlinksInPath()]])
    }

    @Test func plainClickOnAPathDoesNothing() async throws {
        let hosted = try hosted("src/a.swift:3\r\n")
        try await click(hosted, column: 2, modifiers: [])
        #expect(hosted.session.delegateProxy.pathLinkTask == nil)
        #expect(opened.isEmpty)
    }

    @Test func commandDragOffTheCellDoesNothing() async throws {
        let hosted = try hosted("src/a.swift:3\r\n")
        try await click(hosted, column: 2, releaseColumn: 6)
        #expect(hosted.session.delegateProxy.pathLinkTask == nil)
        #expect(opened.isEmpty)
    }

    @Test func missingFileDoesNothing() async throws {
        let hosted = try hosted("src/missing.swift:3\r\n")
        try await click(hosted, column: 2)
        #expect(hosted.session.delegateProxy.pathLinkTask != nil)
        #expect(opened.isEmpty)
        #expect(workspace.revealed.isEmpty)
    }

    @Test func osc8CellIsNotAPath() throws {
        let hosted = try hosted("\u{1B}]8;;https://kite.example/x\u{1B}\\src/a.swift:3\u{1B}]8;;\u{1B}\\\r\n")
        #expect(hosted.view.pathLocation(column: 2, row: 0) == nil)
    }

    @Test func urlCellIsNotAPath() throws {
        let hosted = try hosted("http://x.example/src/a.swift:3\r\n")
        #expect(hosted.view.pathLocation(column: 20, row: 0) == nil)
    }

    @Test func wideCharactersBeforeThePathMapToTheirCells() throws {
        let hosted = try hosted("中文 src/a.swift:3\r\n")
        let location = try #require(hosted.view.pathLocation(column: 6, row: 0))
        #expect(location.cellRanges == [
            TerminalTextPosition(line: 0, column: 5) ..< TerminalTextPosition(line: 0, column: 18),
        ])
    }

    /// The provider gives each session its project root and the App's opener (as `KiteTerminalSessionProvider`).
    @Test func providerPassesTheRootAndTheOpenerToEachSession() async throws {
        let provider = SwiftTermSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            openFileInEditor: { [weak self] in self?.opened.append($0) }
        )
        let session = try #require(provider.makeSession(configuration: configuration()) as? SwiftTermSession)
        #expect(session.delegateProxy.projectRoot == project.path(percentEncoded: false))
        let location = TerminalPathLocation(path: "src/a.swift", line: 2, column: 4, cellRanges: [])
        session.delegateProxy.openPathLocation(location) { nil }
        await session.delegateProxy.pathLinkTask?.value
        #expect(opened == [TerminalEditorLink(
            fileURL: projectFile, line: TerminalFileLine(line: 2, column: 4), projectRoot: project
        )])
    }
}
