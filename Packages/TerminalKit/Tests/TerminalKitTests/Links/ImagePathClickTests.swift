import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// G11 (FR-TERM-100): a ⌘-click on a printed image path asks to view it, for the brief's step 1 cases
/// (absolute outside the project, project-relative, spaces with and without quotes, a soft-wrapped path, backticks,
/// `:` and `)` after it, several in one block). A missing file is reported missing (the viewer says so); a click on
/// the folder part of a spaced guess that names nothing does nothing. The ⌘-hover underline waits for the file; the
/// context menu offers Open Image and Quick Look on an image path only. Temp folders; spies only, nothing opens.
@MainActor
final class ImagePathClickTests {
    let root: URL
    let project: URL
    let outside: String
    let deepFolder: String

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory()
        project = root.appending(path: "project", directoryHint: .isDirectory)
        outside = root.appending(path: "outside").path(percentEncoded: false)
        deepFolder = outside + "/aaaaaaaaaaaaaaaa/bbbbbbbbbbbbbbbbbbbb/cccccccccccccccccccc/dddddddddddddddd"
        let manager = FileManager.default
        try manager.createDirectory(at: project.appending(path: "renders"), withIntermediateDirectories: true)
        try manager.createDirectory(atPath: outside + "/my dir", withIntermediateDirectories: true)
        try manager.createDirectory(atPath: deepFolder, withIntermediateDirectories: true)
        for path in [
            project.appending(path: "renders/a.png").path(percentEncoded: false), outside + "/shot.png",
            outside + "/my dir/shot b.png", deepFolder + "/long-render-name.png", outside + "/two.png",
        ] {
            try Data([0x89, 0x50]).write(to: URL(filePath: path))
        }
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func file(_ path: String) -> URL {
        URL(filePath: path).resolvingSymlinksInPath()
    }

    /// (case, printed text, text to click in, file it opens)
    private var cases: [(String, String, String, URL)] {
        let shot = file(outside + "/shot.png")
        return [
            ("absolute outside the project", "Saved \(outside)/shot.png", "shot.png", shot),
            ("project-relative", "Wrote renders/a.png done", "a.png", file(project.path() + "renders/a.png")),
            ("spaces", "Saved \(outside)/my dir/shot b.png", "b.png", file(outside + "/my dir/shot b.png")),
            (
                "spaces, folder part",
                "Saved \(outside)/my dir/shot b.png",
                "my dir",
                file(outside + "/my dir/shot b.png")
            ),
            ("spaces quoted", "Saved '\(outside)/my dir/shot b.png'", "shot b", file(outside + "/my dir/shot b.png")),
            (
                "soft-wrapped",
                "Saved \(deepFolder)/long-render-name.png",
                "render-name",
                file(deepFolder + "/long-render-name.png")
            ),
            ("backticks", "See `\(outside)/shot.png` now", "shot.png", shot),
            ("colon after", "Output: \(outside)/shot.png: ok", "shot.png", shot),
            ("parenthesis after", "(see \(outside)/shot.png)", "shot.png", shot),
            ("several, second", "\(outside)/shot.png \(outside)/two.png", "two.png", file(outside + "/two.png")),
        ]
    }

    private static func offset(of marker: String, in text: String) throws -> Int {
        let index = try #require(text.range(of: marker)).lowerBound
        return text.distance(from: text.startIndex, to: index) + 1
    }

    @Test func kiteEngineCommandClickOpensEachCase() async throws {
        for (name, text, marker, expected) in cases {
            let harness = try kiteHarness(text)
            let offset = try Self.offset(of: marker, in: text)
            let row = offset / harness.gridColumns
            try harness.click(
                column: Double(offset % harness.gridColumns) + 0.5, row: Double(row) + 0.5, modifiers: .command
            )
            await harness.view.pathLinkTask?.value
            #expect(harness.links.calls == [.openImage(expected, exists: true, .view)], "\(name)")
            #expect(!harness.view.hasSelection, "\(name)")
        }
    }

    @Test func aMissingImageIsReportedMissingButAGuessIsNot() async throws {
        let text = "Saved \(outside)/gone.png and \(outside)/no dir/x.png"
        let harness = try kiteHarness(text)
        try harness.click(column: 8.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(URL(filePath: outside + "/gone.png"), exists: false, .view)])
        let folder = try Self.offset(of: "no dir", in: text)
        let columns = harness.gridColumns
        try harness.click(
            column: Double(folder % columns) + 0.5, row: Double(folder / columns) + 0.5, modifiers: .command
        )
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.count == 1, "a click on a joined guess that names nothing does nothing")
    }

    @Test func kiteEngineHoverUnderlinesOnlyAnExistingImage() async throws {
        let harness = try kiteHarness("A \(outside)/shot.png B \(outside)/gone.png")
        try hover(harness, column: 4.5, row: 0.5)
        await harness.view.imagePathVerifier.checkTask?.value
        #expect(harness.view.linkHover.target?.imagePath != nil)
        #expect(harness.view.linkHover.target?.uri == outside + "/shot.png")
        let gone = try Self.offset(of: "gone", in: "A \(outside)/shot.png B \(outside)/gone.png")
        let columns = harness.gridColumns
        try hover(harness, column: Double(gone % columns) + 0.5, row: Double(gone / columns) + 0.5)
        await harness.view.imagePathVerifier.checkTask?.value
        #expect(harness.view.linkHover.target == nil, "a missing image is never underlined")
    }

    @Test func contextMenuOffersOpenImageAndQuickLookOnAnImagePathOnly() async throws {
        let text = "Saved \(outside)/shot.png ok"
        let harness = try kiteHarness(text)
        let menu = try #require(harness.view.menu(for: harness.mouseEvent(.rightMouseDown, column: 10.5, row: 0.5)))
        #expect(menu.items.prefix(2).map(\.title) == ["Open Image", "Quick Look"])
        #expect(menu.items.prefix(2).allSatisfy { harness.view.validateUserInterfaceItem($0) })
        let quickLook = menu.items[1]
        #expect(quickLook.action == TerminalContextMenuAction.quickLookImage)
        harness.view.quickLookImageFromMenu(quickLook)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openImage(file(outside + "/shot.png"), exists: true, .quickLook)])
        let plain = try #require(harness.view.menu(for: harness.mouseEvent(.rightMouseDown, column: 1.5, row: 0.5)))
        #expect(plain.items.first?.title == "Copy", "no image items off the path")

    }

    // MARK: Harnesses

    private func kiteHarness(_ text: String) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.projectRoot = project.path(percentEncoded: false)
        harness.view.shellFolder = { nil }
        harness.feed(text + "\r\n")
        return harness
    }

    private func hover(_ harness: GridMouseHarness, column: Double, row: Double) throws {
        try harness.view.mouseMoved(with: harness.mouseEvent(
            .mouseMoved,
            column: column,
            row: row,
            modifiers: .command
        ))
    }
}
