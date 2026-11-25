import AppKit
import CoreKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// G11 (FR-TERM-100): a ⌘-click on a printed image path asks to view it on both engines, for the brief's step 1 cases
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
    let workspace = FakeWorkspace()
    private(set) var requests: [TerminalImageRequest] = []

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

    @Test func swiftTermCommandClickOpensEachCase() async throws {
        for (name, text, marker, expected) in cases {
            requests = []
            let hosted = try swiftTermHosted(text)
            let offset = try Self.offset(of: marker, in: text)
            let columns = hosted.view.getTerminal().cols
            try await click(hosted, column: offset % columns, row: offset / columns)
            #expect(requests.map(\.fileURL) == [expected], "\(name)")
            #expect(requests.first?.action == .view && requests.first?.fileExists == true, "\(name)")
            #expect(requests.first?.sessionID == hosted.session.id, "\(name)")
            #expect(workspace.revealed.isEmpty, "\(name): never Finder")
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

    @Test func swiftTermHoverUnderlinesTheSpacedPathWhole() async throws {
        let text = "Saved \(outside)/my dir/shot b.png"
        let hosted = try swiftTermHosted(text)
        let offset = try Self.offset(of: "b.png", in: text)
        let columns = hosted.view.getTerminal().cols
        try await hover(hosted, column: offset % columns, row: offset / columns)
        let candidate = try #require(hosted.view.pathHover.hoveredImage)
        #expect(candidate.path == outside + "/my dir/shot b.png")
        #expect(hosted.view.pathHover.hovered == nil)
        #expect(!hosted.view.pathHover.underlineView.isHidden)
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

        let hosted = try swiftTermHosted(text)
        let event = try mouse(.rightMouseDown, column: 10, row: 0, in: hosted, modifiers: [])
        let swiftTermMenu = try #require(hosted.view.menu(for: event))
        #expect(swiftTermMenu.items.prefix(2).map(\.title) == ["Open Image", "Quick Look"])
        let open = swiftTermMenu.items[0]
        #expect(hosted.view.validateUserInterfaceItem(open))
        hosted.view.openImageFromMenu(open)
        await hosted.session.delegateProxy.pathLinkTask?.value
        #expect(requests.map(\.action) == [.view])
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

    private struct Hosted {
        let session: SwiftTermSession
        let view: KiteTerminalView
        let window: NSWindow
    }

    private func swiftTermHosted(_ text: String) throws -> Hosted {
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
            foregroundInspector: LibprocForegroundProcessInspector(), openFileInEditor: { _ in },
            linkWorkspace: workspace
        )
        session.routeImages { [weak self] request in self?.requests.append(request) }
        let view = session.terminalView
        let size = NSSize(width: 640, height: 200)
        let window = FixedScaleWindow(scale: 2, size: size)
        view.setFrameSize(size)
        window.contentView?.addSubview(view)
        view.feed(text: text + "\r\n")
        return Hosted(session: session, view: view, window: window)
    }

    private func mouse(
        _ type: NSEvent.EventType, column: Int, row: Int, in hosted: Hosted,
        modifiers: NSEvent.ModifierFlags = .command
    ) throws -> NSEvent {
        let size = try #require(hosted.view.cellSize)
        let point = CGPoint(
            x: (CGFloat(column) + 0.5) * size.width, y: hosted.view.frame.height - (CGFloat(row) + 0.5) * size.height
        )
        return try #require(NSEvent.mouseEvent(
            with: type, location: hosted.view.convert(point, to: nil), modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: hosted.window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private func click(_ hosted: Hosted, column: Int, row: Int) async throws {
        try hosted.view.mouseDown(with: mouse(.leftMouseDown, column: column, row: row, in: hosted))
        try hosted.view.mouseUp(with: mouse(.leftMouseUp, column: column, row: row, in: hosted))
        await hosted.session.delegateProxy.pathLinkTask?.value
    }

    private func hover(_ hosted: Hosted, column: Int, row: Int) async throws {
        try hosted.view.pathHover.mouseMoved(with: mouse(.mouseMoved, column: column, row: row, in: hosted))
        await hosted.view.pathHover.imageVerifier.checkTask?.value
    }
}
