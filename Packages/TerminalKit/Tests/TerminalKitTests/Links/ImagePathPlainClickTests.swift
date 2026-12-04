import AppKit
import CoreKit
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
}
