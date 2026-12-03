import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// The real project window with a diff tab open over fakes, and real input for it. Nothing is posted: no input reaches
/// any app. The test host is never the active app, so the window is not really key.
@MainActor
struct DiffHostedWindow {
    /// The system's find bar drops what is typed in the instant it opens (measured), so it opens first.
    static let barOpening: Duration = .milliseconds(300)
    /// Between two typed keys: a fast typist's.
    private static let keyInterval: Duration = .milliseconds(50)
    static let path = GitChangesSample.wordCounter

    let hosted: BranchSnapshotWindow
    let probe: CommitControlProbe

    var window: NSWindow {
        hosted.window
    }

    var workspace: WorkspaceViewModel {
        hosted.workspace
    }

    var tabs: EditorTabsViewModel {
        workspace.editorTabs
    }

    var handle: DiffViewHandle? {
        tabs.activeTab?.diff?.handle
    }

    static func open(
        result: GitDiffResult,
        style: DiffViewStyle = .unified,
        theme: ThemeID = .kiteSky,
        appearance: NSAppearance.Name = .aqua,
        sizes: GitDiffSizes = GitDiffSizes(old: 1000, new: 1000)
    ) async throws -> DiffHostedWindow {
        var options = BranchSnapshotWindow.Options(theme: theme, appearance: appearance)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        let probe = CommitControlProbe()
        options.controlProbe = probe
        options.contentSize = contentSize
        let hosted = try #require(await BranchSnapshotWindow(options))
        hosted.window.orderFront(nil)
        await hosted.project.fixture.diff.setResult(.success(result))
        await hosted.project.fixture.diff.setSizes(sizes)
        let root = SnapshotProject.root
        let url = root.appending(path: path, directoryHint: .notDirectory)
        hosted.project.fixture.textFiles.setText("text", at: url, fingerprint: FakeTextFileService.fingerprint(1))
        hosted.workspace.editorTabs.diffViewStyle = style
        await hosted.workspace.editorTabs.openDiff(
            DiffTabKey(path: GitRepositoryPath(path), side: .unstaged), url: url, repository: root, mode: .preview
        )
        await hosted.workspace.editorTabs.activeTab?.diff?.waitUntilIdle()
        return DiffHostedWindow(hosted: hosted, probe: probe)
    }

    func close() async {
        await hosted.close()
    }

    /// The diff's columns, leading first, once they are on screen.
    func columns() async -> [NSView] {
        _ = await Poll.until { !columnViews.isEmpty && columnViews[0].frame.height > 0 }
        return columnViews
    }

    private var columnViews: [NSView] {
        guard let contentView = window.contentView else {
            return []
        }
        return Self.descendants(of: contentView)
            .filter { String(describing: type(of: $0)) == "DiffColumnView" }
            .sorted { $0.convert(NSPoint.zero, to: nil).x < $1.convert(NSPoint.zero, to: nil).x }
    }

    static func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants)
    }

    /// The window's own size: smaller than any screen, so showing it does not move what the probe measured.
    private static let contentSize = NSSize(width: 1200, height: 700)

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
            pressure: type == .leftMouseUp ? 0 : 1
        ))
    }

    /// One mouse event at `point` of the lines (window coordinates), given to the view the window finds there. Not
    /// through `sendEvent`: the host is never the active app, and the window keeps a first click from a view without
    /// `acceptsFirstMouse` (measured).
    func mouse(_ type: NSEvent.EventType, at point: NSPoint, on column: NSView) throws {
        let content = try #require(window.contentView)
        #expect(content.hitTest(content.superview?.convert(point, from: nil) ?? point) === column)
        let event = try mouseEvent(type, at: point)
        switch type {
        case .leftMouseDown: column.mouseDown(with: event)
        case .leftMouseDragged: column.mouseDragged(with: event)
        default: column.mouseUp(with: event)
        }
    }

    /// A click at `point` of a column.
    func click(_ column: NSView, at point: NSPoint) throws {
        let location = column.convert(point, to: nil)
        try mouse(.leftMouseDown, at: location, on: column)
        try mouse(.leftMouseUp, at: location, on: column)
    }

    /// A click on a control `probe` knows, through the window.
    func click(_ control: CommitControlProbe.Control) throws {
        let frame = try #require(probe.frames[control], "\(control) is not on screen")
        let height = try #require(window.contentView?.bounds.height)
        let point = NSPoint(x: frame.midX, y: height - frame.midY)
        try window.sendEvent(mouseEvent(.leftMouseDown, at: point))
        try window.sendEvent(mouseEvent(.leftMouseUp, at: point))
    }

    /// `text`, key by key, through the window. Addressed to the window as in `DeleteLineKeyRoutingTests`: the text view
    /// does not interpret an event without one.
    static func typeKeys(_ text: String, in window: NSWindow) async throws {
        for character in text {
            let typed = String(character)
            let code = try RealKeyEvent.keyDown(for: Shortcut(key: character, modifiers: [])).keyCode
            try window.sendEvent(#require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: typed, charactersIgnoringModifiers: typed,
                isARepeat: false, keyCode: code
            )))
            try await Task.sleep(for: keyInterval)
        }
    }

    /// The bar is open and has the keyboard: types `text` and waits for its matches.
    func search(for text: String) async throws {
        try await Task.sleep(for: Self.barOpening)
        try await Self.typeKeys(text, in: window)
        #expect(await Poll.until { (handle?.findMatchCount ?? 0) > 0 }, "\(text) has matches")
    }

    /// Runs `body` and puts the system's find pasteboard back: the bar writes what is typed there. Holds
    /// `FindPasteboardMachineLock` meanwhile, so no other Kite test process writes it in between.
    static func keepingFindPasteboard(_ body: () async throws -> Void) async throws {
        let lock = try await FindPasteboardMachineLock.acquire()
        defer { FindPasteboardMachineLock.release(lock) }
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        try await body()
    }
}
