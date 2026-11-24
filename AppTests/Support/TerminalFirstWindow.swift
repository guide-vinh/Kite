import AppKit
import CoreKit
@testable import Kite
import SwiftUI

/// The real project window (`ProjectWindowContent`, fakes only) of the neutral project "lumen-notes" with the project
/// rail, one editor tab open and two terminal tabs whose views are real terminal views (`SampleTerminalOutput`;
/// SwiftTerm by default, either engine through `open(engine:)`), for the terminal-first renders of brief 42 (`max-*`,
/// `read-*`) and `TerminalMinimumWindowColumnsTests`. Kite Sky, the language through `\.locale`. After `open`, change
/// the layout or sizes, then `render`, which feeds `TerminalReadingSample` once the views are laid out and draws the
/// terminal views on their own (`TerminalViewCapture`).
@MainActor
struct TerminalFirstWindow {
    static let root = URL(filePath: "/Developer/lumen-notes", directoryHint: .isDirectory)
    static let file = root.appending(path: "NoteIndex.swift", directoryHint: .notDirectory)
    static let tabTitles = ["zsh — lumen-notes", "zsh — server"]

    /// The window's width: the rail window's minimum at the text size, or a fixed width.
    enum Width {
        case minimum
        case fixed(CGFloat)
    }

    let fixture: WorkspaceFixture
    let workspace: WorkspaceViewModel
    let window: NSWindow
    private let output: SampleTerminalOutput
    private let rail: ProjectRailFixture

    /// Opens the window. `storedPanelHeight`: the bottom panel height in the settings before the window opens;
    /// `bellJump`: the maximized header's bell button for another project (as `ProjectWindowView` sets it); that
    /// project's rail tile shows the bell too, as the registry reports it (the header leaves the button to the rail,
    /// MAX-rail); `engine`: the terminal views' engine (SwiftTerm for the renders).
    static func open(
        size: UITextSize, language: String, appearance: NSAppearance.Name,
        width: Width, height: CGFloat = Layout.windowDefaultHeight, storedPanelHeight: Double? = nil,
        bellJump: TerminalBellJump? = nil, engine: TerminalEngineChoice = .swiftTerm
    ) async -> TerminalFirstWindow {
        let output = SampleTerminalOutput(engine: engine)
        let fixture = makeFixture(sessions: output.sessions(titles: tabTitles))
        if let storedPanelHeight {
            fixture.store.set(storedPanelHeight, for: AppSettings.bottomPanelHeight)
        }
        await fixture.lister.setChildren([
            FileNodeFactory.folder("Sources", in: root),
            FileNodeFactory.folder("Tests", in: root),
            FileNodeFactory.file(file.lastPathComponent, in: root),
            FileNodeFactory.file("Package.swift", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        // The rail shows the window's own status (brief 43 Peer 5 item 2).
        let rail = ProjectRailFixture(
            current: workspace.project.url, projectCount: 2, state: .repository(GitStatusFactory.status(root: root))
        )
        if let bellJump {
            let snapshot = rail.source.snapshots[bellJump.project]
            rail.source.snapshots[bellJump.project] = ProjectRailSnapshot(
                branch: snapshot?.branch, changedFileCount: snapshot?.changedFileCount ?? 0, hasBellMark: true
            )
        }
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.terminalBellJump, bellJump)
            .environment(\.locale, Locale(identifier: language))
            .appTheme(TextSizeSnapshotTests.theme(size))
        let windowWidth = switch width {
        case .minimum: rail.rail.windowMinWidth(at: size.scale)
        case let .fixed(value): value
        }
        let window = SnapshotRenderer.window(
            with: content, appearance: appearance, size: NSSize(width: windowWidth, height: height)
        )
        await workspace.editorTabs.open(file, mode: .permanent)
        await SnapshotSessions.openTabs(tabTitles.count, in: workspace.terminal)
        return TerminalFirstWindow(fixture: fixture, workspace: workspace, window: window, output: output, rail: rail)
    }

    /// Lets the layout settle, writes `sample` into the terminal views, runs `afterFeed` with the real terminal views
    /// (a selection, more output), renders `<name>-<appearance>.png`, and closes everything.
    func render(
        name: String, appearance: String, in directory: URL, sample: String = TerminalReadingSample.text,
        afterFeed: @MainActor ([NSView]) async throws -> Void = { _ in }
    ) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        output.feedSample(sample)
        try await afterFeed(output.realSessions.compactMap { $0.view as? NSView })
        try await SnapshotRenderer.render(
            window, name: name, appearance: appearance, in: directory,
            terminalViews: output.realSessions.compactMap { $0.view as? NSView }
        )
        rail.stop()
        workspace.terminal.terminateAll()
        workspace.close()
        window.close()
    }

    /// The real terminal views' column counts once the layout has settled (UX2-01: the width rule's measure).
    func settledTerminalColumns() async throws -> [Int] {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return output.columns
    }

    /// Closes everything without rendering.
    func close() {
        rail.stop()
        workspace.terminal.terminateAll()
        workspace.close()
        window.close()
    }

    private static func makeFixture(sessions: [FakeTerminalSession]) -> WorkspaceFixture {
        let info = FileInfo(url: file, isDirectory: false, size: 2048, modificationDate: nil)
        let fixture = WorkspaceFixture(
            gitResult: .success(GitStatusFactory.status(root: root)),
            fileInfo: FakeFileInfoProvider(infos: [file: info])
        )
        fixture.sessionProvider.queued = sessions
        fixture.textFiles.setText(
            EditorSnapshotSample.swiftSource, at: file, fingerprint: FakeTextFileService.fingerprint(1)
        )
        return fixture
    }
}
