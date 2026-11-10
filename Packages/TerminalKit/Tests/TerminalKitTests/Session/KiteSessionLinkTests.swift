import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// ⌘-clicked `file://` links in a Kite session (brief T12w B2): the configuration's project root reaches the view; a
/// project file goes to the injected opener with its line and the session's root; a file outside the project, or any
/// file without an opener or without a root, is revealed through a fake workspace. Nothing real is opened or
/// revealed: every session here gets a `FakeWorkspace`, and no shell is started.
@MainActor
final class KiteSessionLinkTests {
    private static let frame = NSRect(x: 0, y: 0, width: 640, height: 240)

    let root: URL
    let project: URL
    let projectFile: URL
    let outsideFile: URL
    let workspace = FakeWorkspace()
    private(set) var opened: [TerminalEditorLink] = []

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

    /// An isolated configuration whose project root is `projectRoot`.
    private func configuration(projectRoot: URL?) throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: root, shell: TerminalTestSupport.systemShell()
        )
        return TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            theme: base.theme, projectRoot: projectRoot
        )
    }

    private func session(projectRoot: URL?, withOpener: Bool = true) throws -> KiteTerminalSession {
        var opener: (@MainActor (TerminalEditorLink) -> Void)?
        if withOpener {
            opener = { [weak self] link in
                self?.opened.append(link)
            }
        }
        let session = try KiteTerminalSession(
            configuration: configuration(projectRoot: projectRoot), options: .default,
            logger: TerminalTestSupport.logger, locale: Locale(identifier: "en_US"),
            foregroundInspector: LibprocForegroundProcessInspector(), seams: KiteTerminalSeams(),
            openFileInEditor: opener, linkWorkspace: workspace
        )
        ScrollerStylePin.pin(session.gridView)
        return session
    }

    /// Hosts the session's view in a window that is never shown, prints an OSC 8 link to `uri` on the first row and
    /// ⌘-clicks it (press and release on the same cell, as `GridMouseHarness.click`).
    private func commandClick(_ uri: String, in session: KiteTerminalSession) throws {
        let view = session.gridView
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.makeFirstResponder(view)
        view.renderNextFrame()
        session.engine.feed(Array(LinkTestContent.osc8(uri).utf8))
        view.renderNextFrame()
        let metrics = view.renderer.metrics
        let location = view.convert(CGPoint(x: 1.5 * metrics.cellWidth, y: 0.5 * metrics.cellHeight), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1
            ))
            if type == .leftMouseDown {
                view.mouseDown(with: event)
            } else {
                view.mouseUp(with: event)
            }
        }
    }

    @Test func projectRootReachesTheViewAsAPlainPath() throws {
        let spaced = root.appending(path: "my project", directoryHint: .isDirectory)
        let withRoot = try session(projectRoot: spaced)
        #expect(withRoot.gridView.projectRoot == spaced.path(percentEncoded: false))
        #expect(withRoot.gridView.projectRoot?.contains("%20") == false)
        let withoutRoot = try session(projectRoot: nil)
        #expect(withoutRoot.gridView.projectRoot == nil)
    }

    @Test func projectFileOpensInTheEditorAtTheFragmentLine() throws {
        let session = try session(projectRoot: project)
        try commandClick(projectFile.absoluteString + "#L5", in: session)
        let expected = TerminalEditorLink(
            fileURL: projectFile.resolvingSymlinksInPath(), line: TerminalFileLine(line: 5), projectRoot: project
        )
        #expect(opened == [expected])
        #expect(workspace.revealed.isEmpty)
        #expect(workspace.opened.isEmpty)
    }

    @Test func fileOutsideTheProjectIsRevealedAndNotOpened() throws {
        let session = try session(projectRoot: project)
        try commandClick(outsideFile.absoluteString + "#L5", in: session)
        #expect(opened.isEmpty)
        #expect(workspace.revealed == [[outsideFile.resolvingSymlinksInPath()]])
        #expect(workspace.opened.isEmpty)
    }

    @Test func withoutAnOpenerAProjectFileIsRevealed() throws {
        let session = try session(projectRoot: project, withOpener: false)
        try commandClick(projectFile.absoluteString + "#L5", in: session)
        #expect(opened.isEmpty)
        #expect(workspace.revealed == [[projectFile.resolvingSymlinksInPath()]])
    }

    @Test func withoutAProjectRootNothingOpensInTheEditor() throws {
        let session = try session(projectRoot: nil)
        try commandClick(projectFile.absoluteString, in: session)
        #expect(opened.isEmpty)
        #expect(workspace.revealed == [[projectFile.resolvingSymlinksInPath()]])
    }

    @Test func providerPassesTheRootAndTheOpenerToEachSession() throws {
        let provider = KiteTerminalSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            foregroundInspector: LibprocForegroundProcessInspector(), options: { .default },
            openFileInEditor: { [weak self] in self?.opened.append($0) }, linkWorkspace: workspace
        )
        let made = try provider.makeSession(configuration: configuration(projectRoot: project))
        let session = try #require(made as? KiteTerminalSession)
        #expect(session.gridView.projectRoot == project.path(percentEncoded: false))
        try commandClick(projectFile.absoluteString + "#12:3", in: session)
        let expected = TerminalEditorLink(
            fileURL: projectFile.resolvingSymlinksInPath(), line: TerminalFileLine(line: 12, column: 3),
            projectRoot: project
        )
        #expect(opened == [expected])
        #expect(workspace.revealed.isEmpty)
    }
}
