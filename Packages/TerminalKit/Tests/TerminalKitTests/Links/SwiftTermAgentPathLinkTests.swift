import AppKit
import CoreKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// SwiftTerm engine, step 50 X4b (FR-TERM-55): in the hosted view an agent tool path or bare path opens in the editor
/// on ⌘-click (line 1, or its printed line) when it is an existing file inside the project, and does nothing outside
/// it or when missing (nothing revealed). Kite's own ⌘-hover underline (`KiteTerminalPathHover`) appears under the
/// path once the check found it, and goes with ⌘. An OSC 8 `file://` link with a `:line` suffix opens at that line.
/// No shell is started; nothing real opens.
@MainActor
final class SwiftTermAgentPathLinkTests {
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

    private func hosted(_ text: String) throws -> Hosted {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: root, shell: TerminalTestSupport.systemShell()
        )
        let configuration = TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            theme: base.theme, projectRoot: project
        )
        let session = SwiftTermSession(
            configuration: configuration, logger: TerminalTestSupport.logger, locale: Locale(identifier: "en_US"),
            localeAvailability: .live(), linkOpener: SpyLinkOpener(),
            foregroundInspector: LibprocForegroundProcessInspector(),
            openFileInEditor: { [weak self] link in self?.opened.append(link) }, linkWorkspace: workspace
        )
        let view = session.terminalView
        ScrollerStylePin.pin(view)
        let window = FixedScaleWindow(scale: 2, size: Self.viewSize)
        view.setFrameSize(Self.viewSize)
        window.contentView?.addSubview(view)
        view.feed(text: text)
        return Hosted(session: session, view: view, window: window)
    }

    private func point(column: Int, row: Int, in view: KiteTerminalView) throws -> CGPoint {
        let size = try #require(view.cellSize)
        return CGPoint(
            x: (CGFloat(column) + 0.5) * size.width,
            y: view.frame.height - (CGFloat(row) + 0.5) * size.height
        )
    }

    private func mouse(
        _ type: NSEvent.EventType, column: Int, row: Int = 0, in hosted: Hosted,
        modifiers: NSEvent.ModifierFlags = .command
    ) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: hosted.view.convert(point(column: column, row: row, in: hosted.view), to: nil),
            modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: hosted.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private func flags(command: Bool, in hosted: Hosted) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .flagsChanged, location: .zero, modifierFlags: command ? .command : [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: hosted.window.windowNumber, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: LinkTestContent.commandKeyCode
        ))
    }

    private func click(_ hosted: Hosted, column: Int) async throws {
        try hosted.view.mouseDown(with: mouse(.leftMouseDown, column: column, in: hosted))
        try hosted.view.mouseUp(with: mouse(.leftMouseUp, column: column, in: hosted))
        await hosted.session.delegateProxy.pathLinkTask?.value
    }

    private func hover(_ hosted: Hosted, column: Int) async throws {
        try hosted.view.pathHover.mouseMoved(with: mouse(.mouseMoved, column: column, in: hosted))
        await hosted.view.pathHover.verifier.checkTask?.value
    }

    private var projectFile: URL {
        project.appending(path: "src/a.swift").resolvingSymlinksInPath()
    }

    private func link(line: Int, column: Int? = nil) -> TerminalEditorLink {
        TerminalEditorLink(
            fileURL: projectFile, line: TerminalFileLine(line: line, column: column), projectRoot: project
        )
    }

    @Test func commandClickOnAnAgentToolPathOpensItAtLineOne() async throws {
        let hosted = try hosted("> Update(src/a.swift)\r\n")
        try await click(hosted, column: 12)
        #expect(opened == [link(line: 1)])
        #expect(workspace.revealed.isEmpty)
    }

    @Test func commandClickOnABarePathAndANumberedToolPath() async throws {
        let hosted = try hosted("Edited src/a.swift; Read(src/a.swift:9:2)\r\n")
        try await click(hosted, column: 9)
        try await click(hosted, column: 28)
        #expect(opened == [link(line: 1), link(line: 9, column: 2)])
    }

    @Test func outsideTheProjectNothingHappens() async throws {
        let outside = root.appending(path: "outside/notes.txt").path(percentEncoded: false)
        let hosted = try hosted("Read(\(outside))\r\n")
        try await click(hosted, column: 8)
        #expect(opened.isEmpty)
        #expect(workspace.revealed.isEmpty, "never revealed in Finder")
    }

    @Test func missingFileNothingHappens() async throws {
        let hosted = try hosted("Update(src/missing.swift)\r\n")
        try await click(hosted, column: 10)
        #expect(hosted.session.delegateProxy.pathLinkTask != nil)
        #expect(opened.isEmpty)
        #expect(workspace.revealed.isEmpty)
    }

    /// The underline sits under the path's cells in row 0, after the check, in the terminal's foreground colour; it
    /// takes no click, and ⌘ up removes it.
    @Test func hoverUnderlinesTheProjectFileUntilCommandIsReleased() async throws {
        let hosted = try hosted("> Update(src/a.swift)\r\n")
        try await hover(hosted, column: 12)
        let size = try #require(hosted.view.cellSize)
        let underline = hosted.view.pathHover.underlineView
        let line = try #require(underline.lines.first)
        #expect(underline.lines.count == 1 && !underline.isHidden)
        #expect(abs(line.minX - 9 * size.width) < 0.01 && abs(line.width - 11 * size.width) < 0.01)
        let rowBottom = hosted.view.frame.height - size.height
        #expect(line.minY >= rowBottom && line.maxY <= rowBottom + size.height / 2, "in the lower half of row 0")
        #expect(underline.color == hosted.view.nativeForegroundColor)
        #expect(hosted.view.hitTest(hosted.view.convert(line.center, to: hosted.view.superview)) === hosted.view)
        try hosted.view.pathHover.modifiersChanged(flags(command: false, in: hosted))
        #expect(hosted.view.pathHover.hovered == nil)
        #expect(underline.isHidden)
    }

    @Test(arguments: ["Update(src/missing.swift)", "Read(OUTSIDE)", "see src/gone.swift"])
    func hoverShowsNothingWhenItWouldNotOpen(text: String) async throws {
        let outside = root.appending(path: "outside/notes.txt").path(percentEncoded: false)
        let hosted = try hosted(text.replacingOccurrences(of: "OUTSIDE", with: outside) + "\r\n")
        try await hover(hosted, column: 8)
        #expect(hosted.view.pathHover.hovered == nil)
        #expect(hosted.view.pathHover.underlineView.isHidden)
    }

    /// Step 49's `path:line` gets the same underline at once (no file system check), as on the Kite engine.
    @Test func lineSuffixPathIsUnderlinedWithoutACheck() throws {
        let hosted = try hosted("error: nothere/x.c:7:1\r\n")
        try hosted.view.pathHover.mouseMoved(with: mouse(.mouseMoved, column: 10, in: hosted))
        #expect(hosted.view.pathHover.hovered?.path == "nothere/x.c")
        #expect(!hosted.view.pathHover.underlineView.isHidden)
    }

    @Test func noUnderlineWithoutCommand() async throws {
        let hosted = try hosted("> Update(src/a.swift)\r\n")
        try hosted.view.pathHover.mouseMoved(with: mouse(.mouseMoved, column: 12, in: hosted, modifiers: []))
        await hosted.view.pathHover.verifier.checkTask?.value
        #expect(hosted.view.pathHover.hovered == nil)
        try hosted.view.pathHover.modifiersChanged(flags(command: true, in: hosted))
        await hosted.view.pathHover.verifier.checkTask?.value
        #expect(hosted.view.pathHover.hovered?.path == "src/a.swift", "⌘ pressed over the path shows it")
    }

    @Test(arguments: [(":12", TerminalFileLine(line: 12)), (":3:4", TerminalFileLine(line: 3, column: 4))])
    func osc8FileLinkWithALineSuffixOpensAtThatLine(suffix: String, line: TerminalFileLine) throws {
        let files = SpyLinkHandler()
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseUp, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 0
        ))
        let proxy = TerminalDelegateProxy(
            target: SpyTerminalDelegate(), linkOpener: SpyLinkOpener(), logger: TerminalTestSupport.logger,
            fileLinkHandler: files, projectRoot: project.path(percentEncoded: false), localHostNames: [],
            currentEvent: { event }
        )
        let uri = project.appending(path: "src/a.swift").absoluteString + suffix
        proxy.requestOpenLink(source: TerminalView(frame: .zero), link: uri, params: [:])
        #expect(files.calls == [.openInEditor(projectFile, line)])
    }
}

private extension CGRect {
    var center: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}
