import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The acting and recording steps of `Audit3Steps`.
extension Audit3Steps {
    static let shiftKey: UInt16 = 0x38
    static let doubleTapGap: Duration = .milliseconds(90)

    func key(_ spec: String, times: Int) async throws {
        guard let stroke = Audit3KeySpec.parse(spec) else { throw EditorCheckError.notFound("key \(spec)") }
        for _ in 0 ..< max(times, 1) {
            try await gate.send(stroke)
            try await Waiter.pause(.milliseconds(120))
        }
    }

    func shiftShift() async throws {
        try gate.tapModifier(virtualKey: Self.shiftKey, flag: .maskShift)
        try await Waiter.pause(Self.doubleTapGap)
        try gate.tapModifier(virtualKey: Self.shiftKey, flag: .maskShift)
    }

    /// Selects the list or outline row that holds the first element whose name starts with `name` (`AXSelected` on
    /// the `AXRow`): the background-mode way to pick a row whose content has no AXPress (a Changes row; a selection
    /// opens the file, as `TerminalDriver.openFromTree` does for the file tree).
    /// A row of the file tree that is not visible is scrolled to (`findTreeRow`).
    func selectRow(_ name: String) async throws {
        var row = find(name, prefix: true).flatMap(Self.enclosingRow)
        if row == nil {
            row = try await findTreeRow(name, prefix: true)
        }
        guard let row else {
            context.log(WindowOutline(context: context).record(focusedWindow, reason: "not found: \(name)"))
            throw EditorCheckError.notFound("the row of \(name)")
        }
        try gate.setAttribute(kAXSelectedAttribute, to: kCFBooleanTrue, on: row)
    }

    private static func enclosingRow(_ element: AXElement) -> AXElement? {
        var current: AXElement? = element
        var steps = 0
        while let candidate = current, candidate.role != kAXRowRole, steps < EditorLimits.windowSearchDepth {
            current = candidate.element(kAXParentAttribute)
            steps += 1
        }
        return current?.role == kAXRowRole ? current : nil
    }

    /// `drag <name> -> <target>`: a real-pointer drag (classic mode, Mac idle) from the element's centre to the upper
    /// quarter of the target's frame, e.g. a rail tile onto the tile above it (AUDIT3 PR7). `(edge)`: the right edge
    /// of the editor area, where a tab splits it. `(strip n)`: the free end of the nth editor strip (`openDropPoint`).
    /// A target ending in ` (middle)` is hit at its frame's centre instead (DROPOPEN4b: a chip's upper quarter is in
    /// the window's title-bar area).
    func dragTo(_ rest: String) async throws {
        let parts = rest.components(separatedBy: " -> ")
        guard parts.count == 2 else { throw EditorCheckError.notFound("drag needs `name -> target`") }
        let source = try require(parts[0], prefix: false)
        let middleSuffix = " (middle)"
        let atMiddle = parts[1].hasSuffix(middleSuffix)
        let name = atMiddle ? String(parts[1].dropLast(middleSuffix.count)) : parts[1]
        let target: CGRect? = if name == "(edge)" {
            try editorEdge()
        } else if name.hasPrefix("(strip ") {
            try openDropPoint(name).map { CGRect(origin: $0, size: .zero) }
        } else {
            try EditorAX.frame(require(name, prefix: false))
        }
        guard let from = EditorAX.frame(source), let to = target else {
            throw EditorCheckError.notFound("frames of \(parts[0]) and \(parts[1])")
        }
        let start = CGPoint(x: from.midX, y: from.midY)
        let end = CGPoint(x: to.midX, y: atMiddle ? to.midY : to.minY + to.height / 4)
        // Nobody uses a hosted runner: the last input there was the check's own.
        let isHosted = ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted"
        let idle = isHosted ? Duration.zero : Timing.pointerDragMinimumIdle
        if let refusal = gate.pointerDragRefusal(from: start, to: end, minimumIdle: idle) {
            throw EditorCheckError.notFound("drag refused: \(refusal)")
        }
        context.log("drag \(Int(start.x)),\(Int(start.y)) -> \(Int(end.x)),\(Int(end.y))")
        try await gate.pointerDrag(from: start, to: end, steps: Limits.pointerDragSteps)
    }

    func click(_ name: String) async throws {
        let element = try require(name, prefix: false)
        guard let frame = EditorAX.frame(element) else { throw EditorCheckError.notFound("frame of \(name)") }
        try await gate.click(at: CGPoint(x: frame.midX, y: frame.midY))
    }

    /// AXShowMenu on the element, then the open menu's items go to the log.
    func showMenu(_ name: String, prefix: Bool = false) async throws {
        let element = try require(name, prefix: prefix)
        do {
            try gate.showMenu(element)
        } catch let InputGateError.accessibilityFailed(_, code) where code == -25205 || code == -25204 {
            // A context menu tracks in a modal loop, so AXShowMenu often answers "cannot complete" while it is open.
            context.log("AXShowMenu answered \(code); looking for the open menu anyway")
        }
        try await Waiter.pause(.milliseconds(500))
        let items = openMenu().map { $0.children.map(MenuBarDump.describe) } ?? ["(no open menu found)"]
        context.log("context menu of \(name): " + items.joined(separator: " | "))
    }

    /// The open context menu: a menu with items, not a menu bar menu, on screen (a frame with a size); the last such
    /// one, since a menu the copy keeps built (a window's document menu) can come first.
    func openMenu() -> AXElement? {
        AXSearch.all(AXQuery(role: kAXMenuRole), under: context.app, maxDepth: 30).last { menu in
            menu.children.contains { $0.role == kAXMenuItemRole } && (menu.bool("AXVisible") ?? true)
                && !(menu.element(kAXParentAttribute)?.role == kAXMenuBarItemRole)
                && (EditorAX.frame(menu).map { $0.width > 0 && $0.height > 0 } ?? false)
        }
    }

    /// `pick Title` or `pick Color > Red` (a submenu's item: its items are read from the item's own menu).
    func pick(_ path: String) throws {
        var items = openMenu()?.children ?? []
        var item: AXElement?
        for title in path.components(separatedBy: " > ") {
            guard let next = items.first(where: { $0.title == title }) else {
                throw EditorCheckError.notFound("menu item \(title)")
            }
            item = next
            items = next.children.first { $0.role == kAXMenuRole }?.children ?? []
        }
        guard let item else { throw EditorCheckError.notFound("menu item \(path)") }
        if !items.isEmpty {
            context.log("submenu \(path): " + items.map(MenuBarDump.describe).joined(separator: " | "))
        }
        try gate.press(item)
    }

    /// `rightclick <name>`: a real-pointer right click on the element's centre (classic mode), then the open context
    /// menu's items go to the log (a row's menu that AXShowMenu does not open).
    func rightClick(_ name: String) async throws {
        let element = try require(name, prefix: true)
        guard let frame = EditorAX.frame(element) else { throw EditorCheckError.notFound("frame of \(name)") }
        try await gate.pointerClick(at: CGPoint(x: frame.midX, y: frame.midY), button: .right)
        try await Waiter.pause(.milliseconds(500))
        let items = openMenu().map { $0.children.map(MenuBarDump.describe) } ?? ["(no open menu found)"]
        context.log("right-click menu of \(name): " + items.joined(separator: " | "))
    }

    /// `clickat <name> = <dx>,<dy>`: a real-pointer click at that offset from the element's top-left corner (into a
    /// view with no element of its own, e.g. a diff's text beside its line-number ruler).
    func clickAt(_ rest: String) async throws {
        let parts = rest.components(separatedBy: " = ")
        let offsets = parts.last?.split(separator: ",").compactMap { Double($0) } ?? []
        guard parts.count == 2,
              offsets.count == 2 else { throw EditorCheckError.notFound("clickat needs `name = dx,dy`") }
        let element = try require(parts[0], prefix: false)
        guard let frame = EditorAX.frame(element) else { throw EditorCheckError.notFound("frame of \(parts[0])") }
        try await gate.pointerClick(at: CGPoint(x: frame.minX + offsets[0], y: frame.minY + offsets[1]))
    }

    /// `axaction <name> = <action>`: a named Accessibility action of the element, e.g. `Name:Close Project`.
    func axAction(_ rest: String) throws {
        let parts = rest.components(separatedBy: " = ")
        guard parts.count == 2 else { throw EditorCheckError.notFound("axaction needs `name = action`") }
        let element = try require(parts[0], prefix: false)
        guard let action = element.actionNames.first(where: { $0 == parts[1] || $0.contains(parts[1]) }) else {
            throw EditorCheckError.notFound("action \(parts[1]) of \(parts[0]) (has \(element.actionNames))")
        }
        try gate.perform(action, on: element)
    }

    func setValue(_ rest: String) throws {
        let parts = rest.components(separatedBy: " = ")
        guard parts.count == 2 else { throw EditorCheckError.notFound("setvalue needs `name = text`") }
        try gate.setValue(parts[1], on: require(parts[0], prefix: false))
    }

    /// The items of a menu-bar menu or submenu, e.g. `File` or `File > Open Recent`.
    func menuDump(_ path: String) {
        let titles = path.components(separatedBy: " > ")
        let item: AXElement? = titles.count == 1
            ? context.app.menuBar?.children.first { $0.title == titles[0] }
            : AXSearch.menuItem(path: titles, in: context.app)
        guard let item else {
            context.log("menudump: no menu \(path)")
            return
        }
        let menu = item.children.first { $0.role == kAXMenuRole } ?? item
        context.log("menu \(path): " + menu.children.map(MenuBarDump.describe).joined(separator: " | "))
    }

    /// Tab pressed `count` times; the focused element after each goes to the log.
    func tabWalk(_ count: Int) async throws {
        var seen: [String] = []
        for index in 1 ... max(count, 1) {
            try await gate.send(KeyStroke(.tab))
            try await Waiter.pause(.milliseconds(250))
            let focus = describeFocus()
            seen.append(focus)
            context.log("tab \(index): \(focus)")
        }
        readoutLines(["# tab walk"] + seen.enumerated().map { "\($0.offset + 1). \($0.element)" })
    }

    func logWindows() {
        for window in context.app.windows {
            let frame = EditorAX.frame(window)
                .map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" }
            let focused = focusedWindow.map { CFEqual($0.raw, window.raw) } ?? false
            context.log("window \"\(window.title ?? "")\" \(frame ?? "?") subrole=\(window.subrole ?? "-")"
                + (focused ? " [focused]" : ""))
        }
    }

    func readout(_ label: String, values _: Bool) {
        let support = AuditBasicSupport(context: context)
        var lines = ["# texts: \(label)"]
        for window in orderedWindows {
            lines.append("## window \"\(window.title ?? "")\"")
            lines += support.texts(in: window)
        }
        readoutLines(lines)
    }

    func dump(_ label: String) {
        var lines = ["# dump: \(label)"]
        for window in orderedWindows {
            lines.append("## window \"\(window.title ?? "")\"")
            lines.append(AXTreeDump.dump(window, maxDepth: EditorLimits.windowSearchDepth, values: true))
        }
        readoutLines(lines)
    }

    func readoutLines(_ lines: [String]) {
        context.log("readout \(L2Evidence(context: context).readout(lines))")
    }

    func shot(_ label: String, window: String?) async {
        let title = window.flatMap { part in context.app.windows.first { ($0.title ?? "").contains(part) }?.title }
        let result = await context.screenshot(windowTitle: title)
        context.log("screenshot \(result.url?.lastPathComponent ?? "skipped \(result.note ?? "")"): \(label)")
    }

    func relaunch(_ rest: String) async throws {
        let words = Set(rest.split(separator: " ").map(String.init))
        let appearance: Appearance? = words.contains("dark") ? .dark : words.contains("light") ? .light : nil
        let language: UILanguage = words.contains("vi") ? .vietnamese : .english
        try await context.relaunch(appearance: appearance, language: language)
        try await Waiter.pause(.seconds(2))
    }

    func shell(_ command: String) async throws {
        let result = try await context.tools.shell.run(
            context.tools.tool("sh"), ["-c", command], extraEnvironment: GitFixtures.environment,
            currentDirectory: context.paths.fixtures
        )
        let output = result.output.split(separator: "\n").prefix(60).joined(separator: "\n")
        context.log("sh (\(result.succeeded ? "ok" : "failed")): \(output)")
    }
}
