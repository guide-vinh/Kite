import AppKit
import CoreKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// IMAGECLICK (FR-TERM-100): with "Open image paths with a single click" on, a plain click on a printed image path
/// whose file exists asks to view it on both engines, also while the program reports the mouse (then nothing is
/// written to the program); a plain click elsewhere, on another path or on a missing image does what it did; a drag
/// from the path selects and opens nothing; the setting off leaves ⌘-click only. Hovering a found image path without ⌘
/// underlines it (no tooltip). Temp folders; spies only, nothing opens.
@MainActor
final class ImagePathPlainClickTests {
    let root: URL
    let outside: String
    let workspace = FakeWorkspace()
    private(set) var requests: [TerminalImageRequest] = []
    static let mouseOn = "\u{1B}[?1000h\u{1B}[?1002h\u{1B}[?1003h\u{1B}[?1006h"
    private static let on = TerminalInputBehavior(opensImagePathsOnClick: true)

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory()
        outside = root.appending(path: "out").path(percentEncoded: false)
        try FileManager.default.createDirectory(atPath: outside, withIntermediateDirectories: true)
        try Data([0x89, 0x50]).write(to: URL(filePath: outside + "/shot.png"))
        try Data("x".utf8).write(to: URL(filePath: outside + "/notes.txt"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var text: String {
        "A \(outside)/shot.png B \(outside)/notes.txt:3 C \(outside)/gone.png D"
    }

    private var shot: URL {
        URL(filePath: outside + "/shot.png").resolvingSymlinksInPath()
    }

    // MARK: Kite engine

    @Test func kitePlainClickOnAFoundImageOpensIt() async throws {
        let harness = try kiteHarness()
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        try harness.click(column: column, row: row)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(shot, exists: true, .view)])
        #expect(!harness.view.hasSelection)
        #expect(harness.bytes.isEmpty)
    }

    @Test func kitePlainClickElsewhereOpensNothing() async throws {
        let harness = try kiteHarness()
        for marker in ["B ", "notes", "gone"] {
            let (column, row) = try cell(marker, harness.gridColumns)
            try await hover(harness, column, row)
            try harness.click(column: column, row: row)
            await harness.view.pathLinkTask?.value
            #expect(harness.view.linkHover.target == nil, "\(marker): not underlined without ⌘")
        }
        #expect(harness.links.calls.isEmpty)
    }

    @Test func kiteDragFromTheImageSelectsAndOpensNothing() async throws {
        let harness = try kiteHarness()
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        try harness.drag(from: (column, row), through: [(column + 3, row)])
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.isEmpty)
        #expect(harness.view.hasSelection, "the drag selected")
    }

    @Test func kiteReportingProgramNeverSeesTheImageClick() async throws {
        let harness = try kiteHarness()
        harness.feed(Self.mouseOn)
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        harness.clearBytes()
        try harness.click(column: column, row: row)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(shot, exists: true, .view)])
        #expect(harness.bytes.isEmpty, "the press and release are not reported")
        let (other, otherRow) = try cell("B ", harness.gridColumns)
        try await hover(harness, other, otherRow)
        harness.clearBytes()
        try harness.click(column: other, row: otherRow)
        #expect(!harness.bytes.isEmpty, "any other click is reported")
        #expect(harness.links.calls.count == 1)
    }

    @Test func kiteSettingOffKeepsCommandClickOnly() async throws {
        let harness = try kiteHarness(behavior: TerminalInputBehavior())
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        #expect(harness.view.linkHover.target == nil)
        try harness.click(column: column, row: row)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.isEmpty)
        try harness.click(column: column, row: row, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(shot, exists: true, .view)])
    }

    @Test func kiteHoverWithoutCommandUnderlinesOnlyTheFoundImage() async throws {
        let harness = try kiteHarness()
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        #expect(harness.view.linkHover.target?.uri == outside + "/shot.png")
        #expect(!harness.view.linkCursorRects.isEmpty, "the pointing hand over its cells")
        #expect(harness.view.toolTip == nil, "no hint popup")
        let (away, awayRow) = try cell("B ", harness.gridColumns)
        try await hover(harness, away, awayRow)
        #expect(harness.view.linkHover.target == nil)
        #expect(harness.view.linkCursorRects.isEmpty)
    }

    /// A double-click on the path: the first click opens the viewer, the second still selects the word and keeps the
    /// keyboard on the terminal; nothing opens twice.
    @Test func kiteDoubleClickStillSelectsTheWord() async throws {
        let harness = try kiteHarness()
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        try harness.click(column: column, row: row, clickCount: 1)
        try harness.click(column: column, row: row, clickCount: 2)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(shot, exists: true, .view)])
        #expect(harness.view.hasSelection)
        #expect(harness.window.firstResponder === harness.view)
    }

    @Test func kiteClickOnAnUnfocusedPaneFocusesItAndOpens() async throws {
        let harness = try kiteHarness()
        harness.window.makeFirstResponder(nil)
        let (column, row) = try cell("shot", harness.gridColumns)
        try await hover(harness, column, row)
        try harness.click(column: column, row: row)
        await harness.view.pathLinkTask?.value
        #expect(harness.window.firstResponder === harness.view)
        #expect(harness.links.calls == [.openImage(shot, exists: true, .view)])
    }

    // MARK: SwiftTerm

    @Test func swiftTermPlainClickOnAFoundImageOpensIt() async throws {
        let hosted = try swiftTermHosted()
        let (column, row) = try cell("shot", hosted.view.getTerminal().cols)
        try await hover(hosted, column, row)
        #expect(hosted.view.pathHover.hoveredImage?.path == outside + "/shot.png", "underlined without ⌘")
        try click(hosted, column, row)
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.map(\.fileURL) == [shot])
        #expect(!hosted.view.selectionActive)
    }

    @Test func swiftTermPlainClickElsewhereOrDragOpensNothing() async throws {
        let hosted = try swiftTermHosted()
        let columns = hosted.view.getTerminal().cols
        for marker in ["B ", "notes", "gone"] {
            let (column, row) = try cell(marker, columns)
            try await hover(hosted, column, row)
            #expect(hosted.view.pathHover.hoveredImage == nil && hosted.view.pathHover.hovered == nil, "\(marker)")
            try click(hosted, column, row)
        }
        let (column, row) = try cell("shot", columns)
        try await hover(hosted, column, row)
        try hosted.view.mouseDown(with: mouse(.leftMouseDown, column, row, in: hosted))
        try hosted.view.mouseDragged(with: mouse(.leftMouseDragged, column + 3, row, in: hosted))
        try hosted.view.mouseUp(with: mouse(.leftMouseUp, column + 3, row, in: hosted))
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.isEmpty)
        #expect(hosted.view.selectionActive, "the drag selected")
    }

    @Test func swiftTermReportingProgramNeverSeesTheImageClick() async throws {
        let hosted = try swiftTermHosted()
        hosted.view.feed(text: Self.mouseOn)
        let columns = hosted.view.getTerminal().cols
        let (column, row) = try cell("shot", columns)
        try await hover(hosted, column, row)
        try click(hosted, column, row)
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.map(\.fileURL) == [shot])
        #expect(hosted.spy.sentBytes.isEmpty, "the press and release are not reported")
        let (other, otherRow) = try cell("B ", columns)
        try click(hosted, other, otherRow)
        #expect(!hosted.spy.sentBytes.isEmpty, "any other click is reported")
    }

    @Test func swiftTermSettingOffKeepsCommandClickOnly() async throws {
        let hosted = try swiftTermHosted(behavior: TerminalInputBehavior())
        let (column, row) = try cell("shot", hosted.view.getTerminal().cols)
        try await hover(hosted, column, row)
        #expect(hosted.view.pathHover.hoveredImage == nil)
        try click(hosted, column, row)
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.isEmpty)
        try click(hosted, column, row, modifiers: .command)
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.map(\.fileURL) == [shot])
    }

    // MARK: Helpers

    /// The middle of the cell one character into `marker` (its column and row, for `columns` per row).
    private func cell(_ marker: String, _ columns: Int) throws -> (Double, Double) {
        let index = try #require(text.range(of: marker)).lowerBound
        let offset = text.distance(from: text.startIndex, to: index) + 1
        return (Double(offset % columns) + 0.5, Double(offset / columns) + 0.5)
    }

    private func kiteHarness(behavior: TerminalInputBehavior = on) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.projectRoot = root.path(percentEncoded: false)
        harness.view.shellFolder = { nil }
        harness.view.inputBehavior = { behavior }
        harness.feed(text + "\r\n")
        return harness
    }

    private func hover(_ harness: GridMouseHarness, _ column: Double, _ row: Double) async throws {
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: column, row: row))
        await harness.view.imagePathVerifier.checkTask?.value
    }

    private struct Hosted {
        let session: SwiftTermSession
        let view: KiteTerminalView
        let window: NSWindow
        let spy: SpyTerminalDelegate
    }

    private func swiftTermHosted(behavior: TerminalInputBehavior = on) throws -> Hosted {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: root, shell: TerminalTestSupport.systemShell()
        )
        let configuration = TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            theme: base.theme, projectRoot: root
        )
        let session = SwiftTermSession(
            configuration: configuration, logger: TerminalTestSupport.logger, locale: Locale(identifier: "en_US"),
            localeAvailability: .live(), linkOpener: SpyLinkOpener(),
            foregroundInspector: LibprocForegroundProcessInspector(), openFileInEditor: { _ in },
            linkWorkspace: workspace
        )
        session.routeImages { [weak self] request in self?.requests.append(request) }
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        let view = session.terminalView
        view.inputBehavior = { behavior }
        let size = NSSize(width: 640, height: 200)
        let window = FixedScaleWindow(scale: 2, size: size)
        view.setFrameSize(size)
        window.contentView?.addSubview(view)
        view.feed(text: text + "\r\n")
        return Hosted(session: session, view: view, window: window, spy: spy)
    }

    private func mouse(
        _ type: NSEvent.EventType, _ column: Double, _ row: Double, in hosted: Hosted,
        modifiers: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
        let size = try #require(hosted.view.cellSize)
        let point = CGPoint(x: column * size.width, y: hosted.view.frame.height - row * size.height)
        return try #require(NSEvent.mouseEvent(
            with: type, location: hosted.view.convert(point, to: nil), modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: hosted.window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private func click(
        _ hosted: Hosted, _ column: Double, _ row: Double, modifiers: NSEvent.ModifierFlags = []
    ) throws {
        try hosted.view.mouseDown(with: mouse(.leftMouseDown, column, row, in: hosted, modifiers: modifiers))
        try hosted.view.mouseUp(with: mouse(.leftMouseUp, column, row, in: hosted, modifiers: modifiers))
    }

    private func hover(_ hosted: Hosted, _ column: Double, _ row: Double) async throws {
        try hosted.view.pathHover.mouseMoved(with: mouse(.mouseMoved, column, row, in: hosted))
        await hosted.view.pathHover.imageVerifier.checkTask?.value
    }
}
