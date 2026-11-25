import ApplicationServices
import Foundation
import LiveCheckCore

/// Reading the copy's project window for the V1 checks (no input here; actions are in `V1Workspace+Actions`):
/// the front project window (title = the project's folder name, or "<file> — <folder>"), the project rail (group
/// "Projects", one button per project labelled with its folder name, value per `V1RailTileState`) and the Kite
/// terminal's text area ("Terminal", value = the visible text). Elements come from the app source (see the report).
@MainActor
struct V1Workspace {
    let context: CheckContext

    var app: AXElement {
        context.app
    }

    /// The project windows: windows that hold the project rail (so the Welcome window, Settings, the About panel and
    /// open panels are not counted).
    var projectWindows: [AXElement] {
        app.windows.filter(isProjectWindow)
    }

    /// A window (not the Welcome window) that holds the project rail, or at least one rail tile (LC2 run 2: the rail
    /// group was not found although the window showed it; the tiles are looked up without it then).
    func isProjectWindow(_ window: AXElement) -> Bool {
        window.role == kAXWindowRole && window.identifier != V1Labels.welcomeIdentifier
            && (rail(in: window) != nil || !tiles(in: window).isEmpty)
    }

    /// The focused window when it is a project window, else the first project window.
    var frontWindow: AXElement? {
        if let focused = app.element(kAXFocusedWindowAttribute), isProjectWindow(focused) {
            return focused
        }
        return projectWindows.first
    }

    func rail(in window: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(label: V1Labels.rail), under: window)
    }

    /// The rail's project buttons in rail order: the buttons that carry the tile's "Close Project" action
    /// (`ProjectRailAccessibilityActions`). The rail group also holds buttons that are no project: Coordinator above
    /// the tiles (step 52, `ProjectRailCoordinatorTile`), "+N" (`ProjectRailMoreButton`) and the footer's Open
    /// Folder…, Recent Projects and Expand/Collapse Rail (`ProjectRailFooterView`); LC2's V1.perf tried to close
    /// "Expand Rail" as the last tile.
    /// Searched under the rail group when it is found, else under the whole window: only rail tiles carry the
    /// "Close Project" action, so the tile test is the same either way (the group's label is not what is asserted).
    func tiles(in window: AXElement) -> [AXElement] {
        AXSearch.all(AXQuery(role: kAXButtonRole), under: rail(in: window) ?? window).filter(isTile)
    }

    func tile(_ name: String, in window: AXElement) -> AXElement? {
        tiles(in: window).first { $0.label == name }
    }

    /// A labelled button with the tile's named "Close Project" action (`ProjectRailAccessibilityActions`).
    func isTile(_ button: AXElement) -> Bool {
        button.label?.isEmpty == false
            && button.actionNames.contains { V1ActionName.matches($0, V1Labels.closeProjectAction) }
    }

    func tileState(_ name: String, in window: AXElement) -> V1RailTileState? {
        tile(name, in: window).map { V1RailTileState(value: $0.valueText) }
    }

    func terminal(in window: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(role: kAXTextAreaRole, label: V1Labels.terminal), under: window)
    }

    /// The visible text of the front window's Kite terminal ("" when none shows).
    var terminalText: String {
        frontWindow.flatMap { terminal(in: $0) }?.valueText ?? ""
    }

    /// The front window shows `name`: its title is the name or "<file> — <name>" (`ProjectWindowTitle`) and the
    /// name's tile says "current project".
    func isShowing(_ name: String) -> Bool {
        guard let window = frontWindow, ProjectWindowTitle.shows(window.title, project: name) else { return false }
        return tileState(name, in: window)?.isCurrent == true
    }

    /// The number of terminal tabs of the shown project: elements with the "Close Tab" action outside the editor's
    /// tab bar (each terminal pill carries that named action, `TerminalTabButton`).
    func terminalTabCount(in window: AXElement) -> Int {
        let editorTabs = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        let editorOwned = editorTabs.map { AXSearch.all(AXQuery(), under: $0).map(\.raw) } ?? []
        return AXSearch.all(AXQuery(role: kAXButtonRole), under: window).filter { element in
            element.actionNames.contains { V1ActionName.matches($0, V1Labels.closeTabAction) }
                && !editorOwned.contains { CFEqual($0, element.raw) }
        }.count
    }

    /// The centre of an element's Accessibility frame, in global top-left screen coordinates.
    func centre(of element: AXElement) -> CGPoint? {
        guard let position = element.attribute(kAXPositionAttribute), let size = element.attribute(kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
              AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &extent)
        else { return nil }
        return CGPoint(x: origin.x + extent.width / 2, y: origin.y + extent.height / 2)
    }

    /// The front window's Terminate / Cancel question's Terminate button, if one shows.
    var terminateButton: AXElement? {
        for window in app.windows {
            if let button = AXSearch.first(AXQuery(role: kAXButtonRole, title: V1Labels.terminate), under: window)
                ?? AXSearch.first(AXQuery(role: kAXButtonRole, label: V1Labels.terminate), under: window)
            {
                return button
            }
        }
        return nil
    }

    /// `ps -axo pid=,ppid=,args=` (read-only).
    func processTree() async throws -> V1ProcessTree {
        let result = try await context.tools.shell.run(context.tools.tool("ps"), ["-axo", "pid=,ppid=,args="])
        return V1ProcessTree(psOutput: result.output)
    }
}
