import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// What the editor-group checks do to the copy, step by step: open a fixture project and a file from its tree,
/// press menu items or their keys, answer questions, close tabs and the project window. Every input goes through
/// `context.gate` (focus guard before each event); every read is Accessibility only. Elements are looked up again for
/// each step, since SwiftUI replaces them as the window changes.
@MainActor
struct EditorDriver {
    let context: CheckContext

    var app: AXElement {
        context.app
    }

    var gate: InputGate {
        context.gate
    }

    // MARK: Project windows

    /// The project's window: titled "<project>" or "<file> — <project>".
    func projectWindow(_ project: String) -> AXElement? {
        app.windows.first { window in
            let title = window.title ?? ""
            return title == project || title.hasSuffix(" — " + project)
        }
    }

    func requireWindow(_ project: String) throws -> AXElement {
        guard let window = projectWindow(project) else { throw EditorCheckError.notFound("window of \(project)") }
        return window
    }

    /// Opens a fixture folder in the running copy (like `open -a <copy> <folder>`) and waits for its window.
    @discardableResult
    func openProject(_ project: String) async throws -> AXElement {
        if projectWindow(project) == nil {
            try await context.openWithCopy([context.fixture(project)])
            guard try await Waiter.until(timeout: EditorTiming.projectOpenWait, { projectWindow(project) != nil })
            else { throw EditorCheckError.timedOut("window of \(project) after opening it") }
        }
        context.log("project window: \(projectWindow(project)?.title ?? "?")")
        return try requireWindow(project)
    }

    /// Closes the project's window by its close button and answers Don't Save / Terminate if asked.
    func closeProject(_ project: String) async throws {
        guard let window = projectWindow(project) else { return }
        guard let button = window.element(kAXCloseButtonAttribute) else {
            throw EditorCheckError.notFound("close button of \(project)")
        }
        try gate.press(button)
        let closed = try await Waiter.until(timeout: EditorTiming.closeWait) {
            if projectWindow(project) == nil {
                return true
            }
            _ = try answer([EditorLabels.dontSave, EditorLabels.terminate])
            return false
        }
        guard closed else { throw EditorCheckError.timedOut("closing the window of \(project)") }
        context.log("closed project \(project)")
    }

    // MARK: Questions

    /// Presses the first button named one of `titles` in any window or sheet of the copy; `nil` when there is none.
    func answer(_ titles: [String]) throws -> String? {
        for window in app.windows {
            for title in titles {
                if let button = EditorAX.named(title, roles: [kAXButtonRole], under: window) {
                    context.log("question answered: \(title)")
                    do {
                        try gate.press(button)
                    } catch InputGateError.accessibilityFailed(_, let code)
                        where EditorAX.named(title, roles: [kAXButtonRole], under: window) == nil
                    {
                        // The press closed the question before Accessibility answered (hosted run 47384414093:
                        // Cancel answered -25205): the button is gone, so it was pressed.
                        context.log("question \(title): AXPress answered AXError \(code), the question is gone")
                    }
                    return title
                }
            }
        }
        return nil
    }

    /// Waits up to `timeout` for a question with one of `titles` and answers it.
    func answerIfAsked(_ titles: [String], timeout: Duration = EditorTiming.questionWait) async throws -> String? {
        var pressed: String?
        _ = try await Waiter.until(timeout: timeout) {
            pressed = try answer(titles)
            return pressed != nil
        }
        return pressed
    }

    // MARK: Tree rows and tabs

    /// The AX row of the sidebar list that shows `name`.
    func row(named name: String, in project: String) throws -> AXElement {
        let window = try requireWindow(project)
        let text = EditorAX.first(under: window) { element in
            element.role == kAXStaticTextRole && EditorAX.names(element).contains(name)
                && ancestor(of: element, role: kAXRowRole) != nil
        }
        guard let text, let row = ancestor(of: text, role: kAXRowRole) else {
            throw EditorCheckError.notFound("list row \(name) in \(project)")
        }
        return row
    }

    /// `row(named:in:)` once the tree lists it (bounded by `EditorTiming.projectContentWait`); on a timeout the
    /// window's outline goes into a readout file (`WindowOutline`).
    func waitForRow(named name: String, in project: String) async throws -> AXElement {
        var row: AXElement?
        _ = try await Waiter.until(timeout: EditorTiming.projectContentWait) {
            row = try? self.row(named: name, in: project) // try?: absent until the tree lists it.
            return row != nil
        }
        guard let row else {
            let outline = WindowOutline(context: context).record(projectWindow(project), reason: "list row \(name)")
            throw EditorCheckError.notFound("list row \(name) in \(project); \(outline)")
        }
        return row
    }

    /// Selects a row like a click (`AXSelected`); if the list refuses the attribute, a click posted to the copy's PID
    /// at the row's centre (the real pointer does not move).
    func select(row name: String, in project: String) async throws {
        let row = try await waitForRow(named: name, in: project)
        do {
            try gate.setAttribute(kAXSelectedAttribute, to: kCFBooleanTrue, on: row)
        } catch InputGateError.accessibilityFailed {
            guard let frame = EditorAX.frame(row) else { throw EditorCheckError.notFound("frame of row \(name)") }
            context.log("row \(name): AXSelected refused, posted click at its centre")
            try await gate.click(at: EditorGeometry.center(frame))
        }
    }

    /// Opens `file` from the tree and waits for its tab to be active (window "<file> — <project>").
    func openFile(_ file: String, in project: String) async throws {
        try await select(row: file, in: project)
        let title = EditorLabels.windowTitle(file: file, project: project)
        guard try await Waiter.until(timeout: EditorTiming.fileOpenWait, { projectWindow(project)?.title == title })
        else { throw EditorCheckError.timedOut("tab \(file) in \(project)") }
    }

    /// The window title, for evidence and tab checks.
    func windowTitle(_ project: String) -> String {
        projectWindow(project)?.title ?? "(no window)"
    }

    /// Closes the active tab (File > Close) and answers Don't Save if asked.
    func closeActiveTab() async throws {
        try gate.pressMenuItem([EditorLabels.fileMenu, EditorLabels.close])
        _ = try await answerIfAsked([EditorLabels.dontSave])
    }

    func ancestor(of element: AXElement, role: String) -> AXElement? {
        var current = element.element(kAXParentAttribute)
        var steps = 0
        while let candidate = current, steps < EditorLimits.windowSearchDepth {
            if candidate.role == role {
                return candidate
            }
            current = candidate.element(kAXParentAttribute)
            steps += 1
        }
        return nil
    }

    // MARK: Menus

    /// Presses a menu item by its key in the current keymap (as a person would type it).
    @discardableResult
    func pressKey(of path: [String]) async throws -> KeyStroke {
        guard let item = EditorAX.menuItem(path, in: app) else { throw InputGateError.menuItemNotFound(path) }
        guard let stroke = EditorAX.keyStroke(of: item) else { throw EditorCheckError.noKey(path) }
        context.log("\(path.joined(separator: " > ")): key \(stroke)")
        try await gate.send(stroke)
        return stroke
    }

    func isChecked(_ path: [String]) throws -> Bool {
        guard let item = EditorAX.menuItem(path, in: app) else { throw InputGateError.menuItemNotFound(path) }
        return EditorAX.isChecked(item)
    }

    func isEnabled(_ path: [String]) throws -> Bool {
        guard let item = EditorAX.menuItem(path, in: app) else { throw InputGateError.menuItemNotFound(path) }
        return item.isEnabled ?? false
    }

    /// Waits until the checkmark of a menu item is `checked`.
    func waitForCheck(_ path: [String], _ checked: Bool) async throws -> Bool {
        try await Waiter.until(timeout: EditorTiming.uiWait) { try isChecked(path) == checked }
    }

    /// Takes a screenshot and logs where it is (for the parts a person judges).
    @discardableResult
    func screenshot(_ what: String) async throws -> URL? {
        try await Waiter.pause(EditorTiming.drawSettle)
        let shot = await context.screenshot()
        context.log("screenshot (\(what)): \(shot.url?.path ?? "none") \(shot.note ?? "")")
        return shot.note == nil ? shot.url : nil
    }
}
