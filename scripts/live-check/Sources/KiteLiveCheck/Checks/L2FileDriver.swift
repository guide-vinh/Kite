import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the copy for the single-file-open checks (`L2.sfo.*`, FR-PRJ-11), built on `T43Driver` → `TerminalDriver`
/// → `V1Workspace`. Files are handed over by path with `CheckContext.openWithCopy` — LaunchServices' open of the
/// copy's own bundle path with the files (what `open -a <copy path> <file>` does; never by name, no activation) —
/// or through the copy's File > Open File… panel. What this adds: the `lc2/sfo` fixture folders, the window title,
/// the editor's tabs and text, and the tree's selected rows.
@MainActor
struct L2FileDriver {
    let t43: T43Driver

    init(context: CheckContext) {
        t43 = T43Driver(context: context)
    }

    var context: CheckContext {
        t43.context
    }

    var terminal: TerminalDriver {
        t43.terminal
    }

    // MARK: Fixtures

    /// Makes `lc2/sfo/…`: the notes and other projects, the loose folder (with `locked.txt`) and the solo folder, each
    /// an empty git repository, so a file of it handed over by path opens that folder as its project whatever
    /// repository may hold the agent folder (`FileOpenRouter`, ADR 2026-12-04-document-types).
    func makeFixtures() async throws {
        let files: [(String, [String])] = [
            (L2Fixtures.notesProject, L2Fixtures.notesFiles),
            (L2Fixtures.otherProject, [L2Fixtures.otherFile]),
            (L2Fixtures.looseFolder, [L2Fixtures.looseFile, L2Fixtures.lockedFile]),
            (L2Fixtures.soloFolder, [L2Fixtures.soloFile]),
            (L2Fixtures.repoProject, []),
        ]
        for (folder, names) in files {
            let url = try t43.makeFolder(folder)
            try await GitFixtures(tools: context.tools, fixtures: context.fixture(L2Fixtures.root))
                .initRepository(at: url)
            for name in names {
                try Data(L2Fixtures.text(of: name).utf8).write(to: url.appendingPathComponent(name))
            }
        }
        let nested = try t43.makeFolder(L2Fixtures.repoFileFolder) // Inside repo: no repository of its own.
        let repoFile = nested.appendingPathComponent(L2Fixtures.repoFile)
        try Data(L2Fixtures.text(of: L2Fixtures.repoFile).utf8).write(to: repoFile)
    }

    func file(_ folder: String, _ name: String) -> URL {
        context.fixture(folder).appendingPathComponent(name)
    }

    /// Ends a check: closes every project, drops the tab record, removes `lc2/`.
    func finish() async {
        await t43.finishClean()
        t43.removeFixture(L2Fixtures.root)
    }

    // MARK: Reading the front project window

    var title: String {
        terminal.workspace.frontWindow?.title ?? "no project window"
    }

    /// Waits until the front window's title is "<file> — <project>" and its tile says current project.
    func waitForFile(_ file: String, in project: String) async throws -> Bool {
        try await Waiter.until(timeout: Timing.l2FileOpenWait) {
            title == L2Labels.windowTitle(file: file, project: project) && terminal.shows(project)
        }
    }

    /// Whether the copy shows its Welcome window (an open from the system must never bring it back).
    var welcomeShows: Bool {
        terminal.workspace.app.windows.contains { $0.identifier == V1Labels.welcomeIdentifier }
    }

    /// "Welcome shows" or "Welcome hidden", for a readout.
    var welcomeState: String {
        welcomeShows ? "Welcome shows" : "Welcome hidden"
    }

    /// The editor tab bar's file names in strip order (each name once).
    func editorTabs(among names: [String]) -> [String] {
        guard let window = terminal.workspace.frontWindow,
              let bar = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window) else { return [] }
        let found = names.compactMap { name -> (String, CGFloat)? in
            let element = AXSearch.all(AXQuery(), under: bar).first { $0.label?.contains(name) == true }
            return element.map { (name, TerminalAX.frame(of: $0)?.minX ?? 0) }
        }
        return found.sorted { $0.1 < $1.1 }.map(\.0)
    }

    /// The editor's text ("" when no editor text area shows).
    var editorText: String {
        guard let window = terminal.workspace.frontWindow else { return "" }
        let editor = AXSearch.first(AXQuery(role: kAXTextAreaRole, label: EditorLabels.editorTextArea), under: window)
        return editor?.valueText ?? ""
    }

    /// The file tree's selected rows, by the texts inside them.
    func selectedTreeRows() -> [String] {
        guard let window = terminal.workspace.frontWindow else { return [] }
        return AXSearch.all(AXQuery(role: kAXRowRole), under: window)
            .filter { $0.bool(kAXSelectedAttribute) == true }
            .map { TerminalAX.texts(under: $0).joined(separator: " ") }
    }

    /// The front window's rail tiles (none without a project window).
    var tiles: [String] {
        do {
            return try terminal.tileNames()
        } catch {
            return []
        }
    }

    /// "title …; tabs …; tiles …; tree selection …; editor text …" for a readout.
    func state(_ names: [String]) -> [String] {
        [
            "window title: \(title)",
            "editor tabs: \(editorTabs(among: names).joined(separator: ", "))",
            "rail tiles: \(tiles.joined(separator: ", "))",
            "tree selection: \(selectedTreeRows().joined(separator: " | "))",
            "editor text: \(editorText.debugDescription)",
        ]
    }
}
