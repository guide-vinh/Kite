import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// FOLDERLINK (FR-TERM-107) on the real view with a spy handler: a plain click and a ⌘-click on a found folder path ask
/// for Finder; a drag, a double click, other text and the setting off open nothing. While the program reports the mouse
/// it gets nothing of the click, and the whole of a drag or a double click. Temp folders; nothing opens.
@MainActor
final class FolderPathClickTests {
    let root: URL
    let folder: String
    private static let on = TerminalInputBehavior(opensFolderPathsOnClick: true)
    /// Longer than any test runs: the folder stays waiting until the next press.
    private static let never = Duration.seconds(600)

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory()
        folder = root.appending(path: "file-mau").path(percentEncoded: false)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: root.path() + "Tools.app", withIntermediateDirectories: true)
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var text: String {
        "A \(folder) B \(root.path())gone C `\(root.path())Tools.app` D"
    }

    @Test func plainClickOpensTheFolder() async throws {
        let harness = try makeHarness()
        try await hoverAndClick(harness, "file-mau")
        #expect(openedFolders(harness) == [folder])
        #expect(!harness.view.hasSelection)
        #expect(harness.bytes.isEmpty)
    }

    @Test func aPackageIsSelectedNotOpened() async throws {
        let harness = try makeHarness()
        try await hoverAndClick(harness, "Tools")
        guard case let .revealInFinder(url) = harness.links.calls.first else {
            Issue.record("not revealed: \(harness.links.calls.count) calls")
            return
        }
        #expect(url.lastPathComponent == "Tools.app")
        #expect(harness.links.calls.count == 1)
    }

    @Test func plainClickElsewhereOpensNothing() async throws {
        let harness = try makeHarness()
        for marker in ["B ", "gone"] {
            try await hoverAndClick(harness, marker)
            #expect(harness.view.linkHover.target == nil, "\(marker)")
        }
        #expect(harness.links.calls.isEmpty)
    }

    @Test func hoverUnderlinesOnlyOnceTheFolderWasFound() async throws {
        let harness = try makeHarness()
        let (column, row) = try cell("file-mau", harness)
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: column, row: row))
        #expect(harness.view.linkHover.target == nil, "not before the check")
        await harness.view.folderPathVerifier.checkTask?.value
        #expect(harness.view.linkHover.target?.uri == folder)
        #expect(!harness.view.linkCursorRects.isEmpty)
        #expect(harness.view.toolTip == nil)
    }

    @Test func settingOffKeepsCommandClick() async throws {
        let harness = try makeHarness(behavior: TerminalInputBehavior(opensImagePathsOnClick: true))
        try await hoverAndClick(harness, "file-mau")
        #expect(harness.view.linkHover.target == nil)
        #expect(harness.links.calls.isEmpty)
        try await hoverAndClick(harness, "file-mau", modifiers: .command)
        #expect(openedFolders(harness) == [folder])
    }

    /// f3 step 54 (run 48228122580): ⌘ held for the press only, so the hover never checked the folder.
    @Test func commandClickBeforeTheCheckOpensTheFolder() async throws {
        let harness = try makeHarness(behavior: TerminalInputBehavior())
        let (column, row) = try cell("file-mau", harness)
        try await hover(harness, column, row)
        try harness.click(column: column, row: row, modifiers: .command)
        await settle(harness)
        #expect(openedFolders(harness) == [folder])
        try await hover(harness, column, row)
        let (gone, goneRow) = try cell("gone", harness)
        try harness.click(column: gone, row: goneRow, modifiers: .command)
        await settle(harness)
        #expect(harness.links.calls.count == 1, "a missing folder opens nothing")
    }

    @Test func dragSelectsAndOpensNothing() async throws {
        let harness = try makeHarness()
        let (column, row) = try cell("file-mau", harness)
        try await hover(harness, column, row)
        try harness.drag(from: (column, row), through: [(column + 3, row)])
        await settle(harness)
        #expect(harness.links.calls.isEmpty)
        #expect(harness.view.hasSelection)
    }

    @Test func doubleClickSelectsAndOpensNothing() async throws {
        let harness = try makeHarness(delay: Self.never)
        let (column, row) = try cell("file-mau", harness)
        try await hover(harness, column, row)
        try harness.click(column: column, row: row)
        let waiting = try #require(harness.view.mouse.waitingFolder?.task, "the control: one click would open it")
        try harness.click(column: column, row: row, clickCount: 2)
        await waiting.value
        #expect(waiting.isCancelled)
        #expect(harness.view.mouse.waitingFolder == nil)
        #expect(harness.links.calls.isEmpty)
        #expect(harness.view.hasSelection)
    }

    // MARK: A program that reports the mouse

    @Test func reportingProgramGetsNothingOfTheClick() async throws {
        for modifiers in [[], NSEvent.ModifierFlags.command] {
            let harness = try makeHarness(reporting: true)
            let (column, row) = try cell("file-mau", harness)
            try await hover(harness, column, row, modifiers: modifiers)
            harness.clearBytes()
            try harness.click(column: column, row: row, modifiers: modifiers)
            await settle(harness)
            #expect(openedFolders(harness) == [folder])
            #expect(harness.bytes.isEmpty)
        }
        let harness = try makeHarness(reporting: true)
        for modifiers in [[], NSEvent.ModifierFlags.command] {
            let (column, row) = try cell("gone", harness)
            try await hover(harness, column, row, modifiers: modifiers)
            harness.clearBytes()
            try harness.click(column: column, row: row, modifiers: modifiers)
            #expect(!harness.bytes.isEmpty, "the control: a click on a missing folder is the program's")
        }
    }

    @Test func reportingProgramGetsAWholeDrag() async throws {
        let dragged = try await reportedBytes("file-mau", on: true) { harness, column, row in
            try harness.drag(from: (column, row), through: [(column + 3, row)])
        }
        let plain = try await reportedBytes("file-mau", on: false) { harness, column, row in
            try harness.drag(from: (column, row), through: [(column + 3, row)])
        }
        #expect(!plain.isEmpty)
        #expect(dragged == plain, "as without the folder click")
    }

    @Test func reportingProgramGetsAWholeDoubleClick() async throws {
        let twice = { (harness: GridMouseHarness, column: Double, row: Double) in
            try harness.click(column: column, row: row)
            try harness.click(column: column, row: row, clickCount: 2)
        }
        let clicked = try await reportedBytes("file-mau", on: true, twice)
        let plain = try await reportedBytes("file-mau", on: false, twice)
        #expect(!plain.isEmpty)
        #expect(clicked == plain, "as without the folder click")
    }

    // MARK: Helpers

    /// What the program gets for `action` on the folder, with the setting on or off; nothing may open.
    private func reportedBytes(
        _ marker: String, on: Bool, _ action: (GridMouseHarness, Double, Double) throws -> Void
    ) async throws -> [UInt8] {
        let behavior = on ? Self.on : TerminalInputBehavior()
        let harness = try makeHarness(behavior: behavior, delay: Self.never, reporting: true)
        let (column, row) = try cell(marker, harness)
        try await hover(harness, column, row)
        harness.clearBytes()
        try action(harness, column, row)
        #expect(harness.view.mouse.waitingFolder == nil)
        #expect(harness.links.calls.isEmpty)
        return Array(harness.bytes)
    }

    private func cell(_ marker: String, _ harness: GridMouseHarness) throws -> (Double, Double) {
        let index = try #require(text.range(of: marker)).lowerBound
        let offset = text.distance(from: text.startIndex, to: index) + 1
        return (Double(offset % harness.gridColumns) + 0.5, Double(offset / harness.gridColumns) + 0.5)
    }

    private func makeHarness(
        behavior: TerminalInputBehavior = on, delay: Duration = .zero, reporting: Bool = false
    ) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.shellFolder = { nil }
        harness.view.inputBehavior = { behavior }
        harness.view.mouse.folderOpenDelay = { delay }
        harness.feed(text + "\r\n" + (reporting ? ImagePathPlainClickTests.mouseOn : ""))
        return harness
    }

    private func hover(
        _ harness: GridMouseHarness, _ column: Double, _ row: Double, modifiers: NSEvent.ModifierFlags = []
    ) async throws {
        let event = try harness.mouseEvent(.mouseMoved, column: column, row: row, modifiers: modifiers)
        harness.view.mouseMoved(with: event)
        await harness.view.folderPathVerifier.checkTask?.value
    }

    private func hoverAndClick(
        _ harness: GridMouseHarness, _ marker: String, modifiers: NSEvent.ModifierFlags = []
    ) async throws {
        let (column, row) = try cell(marker, harness)
        try await hover(harness, column, row, modifiers: modifiers)
        try harness.click(column: column, row: row, modifiers: modifiers)
        await settle(harness)
    }

    /// Waits for a waiting folder, then for the lookup that opens it.
    private func settle(_ harness: GridMouseHarness) async {
        await harness.view.mouse.waitingFolder?.task.value
        await harness.view.pathLinkTask?.value
    }

    /// The folders asked for, without a trailing slash and as the fixture spells them.
    private func openedFolders(_ harness: GridMouseHarness) -> [String] {
        harness.links.calls.map { call in
            guard case let .openFolder(url) = call else {
                return "\(call)"
            }
            let same = url.resolvingSymlinksInPath() == URL(filePath: folder).resolvingSymlinksInPath()
            return same ? folder : url.path()
        }
    }
}
