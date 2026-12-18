import AppKit
import ApplicationServices
import LiveCheckCore

/// BASICS2: what a person does with the pointer and the keyboard, at the HID tap. GitHub-hosted runner only.
///
///     row <id> <what> (the expectations after it belong to that row of LIST.md)
///     hkey <key> [times] | htype <text> (\n is Return) | hinput <input source id>
///     hclick <count> <target> [+mods] | hright <target> | hmiddle <target> | hhover <target> | hwheel <lines> <target>
///     hdrag [hold=<ms>] <target> -> <target> [+mods] (the press is held that long before and after the move)
///     hdock <app name | (copy)> <path> (the path dragged onto that Dock icon; the source stays alive for `dockRest`)
///     copytext <text> | expect-paste <text> | notepaste (through `zz.txt` of the project, with ⌘C and ⌘V in Kite)
///     expect-sel <text> (the focused element's selected text) | notesel | windowsof <bundle id part> | closeapp
/// <bundle id part>
///     expect-sh <command> (run in the fixtures folder until it succeeds, at most `Timing.treeWait` or 4 s)
///     has-ed <text> | no-ed <text> | has-term <text> | no-term <text> (an editor or terminal shows it; waits 4 s)
///     expect-on <menu path> | expect-off <menu path> | expect-there <target> | expect-gone <target>
///     expect-dockmenu <item title> (the open menu of the copy's Dock icon has it, after `hright dock:`)
///     expect-frontapp <bundle id part> | markframe | expect-moved | expect-unmoved
/// Targets: ed:<text> term:<text> (the middle of its last occurrence; `<` or `>` after the colon: its start or end),
/// tree:<row>, tab:<label prefix> (an editor tab of the focused window's strips), dock:, win:<dx>,<dy> (from the
/// focused window's top left; negative: from the bottom right),
/// scr:<x>,<y>, ~<name prefix>, <name>. `\n` is a line break in texts.
extension Audit3Steps {
    static let shWait: Duration = .seconds(4)
    static let dockRest: Duration = .seconds(6)

    private var hand: HostedHand {
        HostedHand(gate: gate)
    }

    func runBasics(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "row": context.log("ROW \(rest)")
        case "hkey": try await repeatedKey(rest)
        case "htype": try await hand.type(Self.unescape(rest))
        case "hinput": try await context.log("input source: \(hand.selectInputSource(rest))")
        case "hclick":
            let (count, tail) = Self.split(rest)
            let (target, modifiers) = Self.modifiers(tail)
            let spot = try point(target)
            context.log("hclick \(target) at \(Int(spot.x)),\(Int(spot.y))") // B2RJUDGE2: proves where a click landed.
            try await hand.click(at: spot, count: Int(count) ?? 1, modifiers: modifiers)
        case "hright": try await handRightClick(rest)
        case "hmiddle": try await hand.click(at: point(rest), button: .center)
        case "hhover":
            try await hand.move(to: point(rest))
        case "hwheel":
            let (lines, target) = Self.split(rest)
            try await hand.wheel(lines: Int32(lines) ?? -3, at: point(target))
        case "hdrag": try await handDrag(rest)
        case "hdock": try await dropOnDockIcon(rest)
        case "copytext": // Typed into the scratch file and copied there: the harness itself never touches the
            // clipboard.
            try await openScratch()
            try await hand.type(Self.unescape(rest))
            for key in ["cmd+a", "cmd+c"] {
                try await handKey(key)
            }
        case "notepaste": try await context.log("pasted: \(Self.escape(pastedText()))")
        case "windowsof": logWindows(of: rest)
        case "closeapp": try await closeOtherApp(rest)
        case "expect-dockmenu":
            let titles = dockMenu()?.children.compactMap(\.title) ?? []
            verdict.expect(titles.contains(rest), "the Dock menu has \"\(rest)\" (is: \(titles))")
        case "notesel": context.log("selected: \(Self.escape(selectedText ?? "(none)"))")
        case "markframe": try markFrame()
        default: return try await runBasicExpectation(verb, rest, verdict: &verdict)
        }
        return true
    }

    /// `hkey <key> [count]`: the key pressed count times, a rest after each.
    private func repeatedKey(_ rest: String) async throws {
        let parts = rest.split(separator: " ").map(String.init)
        guard let stroke = Audit3KeySpec.parse(parts.first ?? "")
        else { throw EditorCheckError.notFound("key \(rest)") }
        for _ in 0 ..< (parts.count > 1 ? Int(parts[1]) ?? 1 : 1) {
            try await hand.key(stroke)
            try await Waiter.pause(HostedHand.rest)
        }
    }

    /// `hright <target>`: a right click, then the open menu's items logged.
    private func handRightClick(_ rest: String) async throws {
        try await hand.click(at: point(rest), button: .right)
        try await Waiter.pause(.milliseconds(500))
        let menu = rest == "dock:" ? dockMenu() : openMenu()
        let items = menu.map { $0.children.map(MenuBarDump.describe) } ?? ["(no open menu found)"]
        context.log("right-click menu of \(rest): " + items.joined(separator: " | "))
    }

    /// The open menu of the copy's Dock icon: the Dock's own menu, a child of the icon (BASICS3).
    private func dockMenu() -> AXElement? {
        attention.dockItem()?.children.first { $0.role == kAXMenuRole }
    }

    /// `hdrag [hold=ms] <a> -> <b>`: a real-pointer drag.
    private func handDrag(_ rest: String) async throws {
        var (path, modifiers) = Self.modifiers(rest)
        var hold = HostedHand.rest
        if path.hasPrefix("hold="), let space = path.firstIndex(of: " ") {
            hold = .milliseconds(Int(path[path.index(path.startIndex, offsetBy: 5) ..< space]) ?? 150)
            path = String(path[path.index(after: space)...])
        }
        let sides = path.components(separatedBy: " -> ")
        guard sides.count == 2 else { throw EditorCheckError.notFound("hdrag needs `a -> b`") }
        let (start, end) = try (point(sides[0]), point(sides[1]))
        context.log("hdrag \(start) -> \(end)")
        try await hand.drag(from: start, to: end, modifiers: modifiers, hold: hold)
    }

    /// `windowsof <bundle id part>`: the window titles of the matching apps, logged.
    private func logWindows(of rest: String) {
        let running = NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier?.contains(rest) == true }
        let titles = running.flatMap { WindowLocator.windows(pid: $0.processIdentifier).map { $0.title ?? "-" } }
        context.log("windows of \(rest): \(titles)")
    }

    private func runBasicExpectation(
        _ verb: String,
        _ rest: String,
        verdict: inout EditorVerdict
    ) async throws -> Bool {
        switch verb {
        case "expect-paste":
            let pasted = try await pastedText()
            verdict.expect(
                pasted == Self.unescape(rest),
                "⌘V gives \"\(rest)\" (gave: \(Self.escape(pasted).prefix(300)))"
            )
        case "expect-sel":
            let wanted = Self.unescape(rest)
            let isThere = try await Waiter.until(timeout: Self.shWait) { (selectedText ?? "") == wanted }
            verdict.expect(isThere, "selected \"\(rest)\" (is: \(Self.escape(selectedText ?? "(none)").prefix(200)))")
        case "expect-sh":
            try await expectShell(rest, verdict: &verdict)
        case "has-ed", "no-ed", "has-term", "no-term":
            let wanted = Self.unescape(rest)
            let isIn = verb.hasPrefix("has")
            let isRight = try await Waiter.until(timeout: Self.shWait) {
                (verb.hasSuffix("ed") ? editorTexts() : terminalTexts()).contains { $0.contains(wanted) } == isIn
            }
            verdict.expect(
                isRight,
                "\(verb.hasSuffix("ed") ? "an editor" : "a terminal") \(isIn ? "shows" : "does not show") \"\(rest)\""
            )
        case "expect-on", "expect-off":
            let item = AXSearch.menuItem(path: rest.components(separatedBy: " > "), in: context.app)
            let state = item.map { $0.bool(kAXEnabledAttribute) == true ? "on" : "off" } ?? "missing"
            verdict.expect(
                state == (verb == "expect-on" ? "on" : "off"),
                "\(rest) is \(verb.dropFirst(7)) (is \(state))"
            )
        case "expect-there", "expect-gone":
            let wanted = verb == "expect-there"
            let isRight = try await Waiter.until(timeout: Self.shWait) { ((try? point(rest)) != nil) == wanted }
            verdict.expect(isRight, "\(rest) is \(wanted ? "there" : "not there")")
        case "expect-frontapp":
            let isRight = try await Waiter
                .until(timeout: Self.shWait) { gate.frontmostBundleID?.contains(rest) == true }
            verdict.expect(isRight, "the app in front is \(rest) (is \(gate.frontmostBundleID ?? "none"))")
        case "expect-moved", "expect-unmoved":
            let old = try String(contentsOf: frameFile, encoding: .utf8)
            let now = frameText
            verdict.expect(
                (old != now) == (verb == "expect-moved"),
                "\(verb.dropFirst(7)): frame was \(old), is \(now)"
            )
        default: return false
        }
        return true
    }

    /// `expect-sh <command>`: the command succeeds in the fixtures folder within `shWait`.
    private func expectShell(_ rest: String, verdict: inout EditorVerdict) async throws {
        var output = ""
        let isThere = try await Waiter.until(timeout: Self.shWait) {
            let result = try await context.tools.shell.run(
                context.tools.tool("sh"), ["-c", rest], extraEnvironment: GitFixtures.environment,
                currentDirectory: context.paths.fixtures
            )
            output = result.output
            return result.succeeded
        }
        verdict.expect(isThere, "`\(rest)` succeeds (said: \(Self.escape(output).prefix(200)))")
    }

    // MARK: Reading

    private func handKey(_ spec: String) async throws {
        guard let stroke = Audit3KeySpec.parse(spec) else { throw EditorCheckError.notFound("key \(spec)") }
        try await hand.key(stroke)
        try await Waiter.pause(.milliseconds(250))
    }

    /// `zz.txt` of the project, open, focused and empty.
    private func openScratch() async throws {
        try await hand.click(at: point("tree:zz.txt"), count: 2)
        try await Waiter.pause(.seconds(1))
        guard let area = AXSearch.all(AXQuery(role: kAXTextAreaRole), under: context.app)
            .first(where: { $0.label == "Editor" }),
            let frame = EditorAX.frame(area)
        else { throw EditorCheckError.notFound("the editor of zz.txt") }
        // The area's frame is the whole document; once scrolled, click inside its scroll view (run 48736079199).
        let shown = area.element(kAXParentAttribute).flatMap(EditorAX.frame).map { $0.intersection(frame) } ?? frame
        try await hand.click(at: CGPoint(x: shown.minX + 80, y: shown.minY + 12))
        for key in ["cmd+a", "backspace"] {
            try await handKey(key)
        }
    }

    private func pastedText() async throws -> String {
        try await openScratch()
        context.log("scratch focus before ⌘V: \(describeFocus())")
        try await handKey("cmd+v")
        try await Waiter.pause(.milliseconds(500))
        return context.app.focusedElement?.valueText ?? "(nothing focused)"
    }

    private var selectedText: String? {
        context.app.focusedElement?.string(kAXSelectedTextAttribute)
    }

    private var frameFile: URL {
        context.paths.fixtures.appending(path: ".markframe")
    }

    private var frameText: String {
        focusedWindow.flatMap(EditorAX.frame).map { "\($0)" } ?? "none"
    }

    private func markFrame() throws {
        try frameText.write(to: frameFile, atomically: true, encoding: .utf8)
        context.log("frame \(frameText)")
    }

    static func unescape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\n", with: "\n").replacingOccurrences(of: "\\t", with: "\t")
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\t", with: "\\t")
    }

    /// `target +cmd+shift`: the target and the modifiers held.
    private static func modifiers(_ text: String) -> (String, KeyModifiers) {
        guard let range = text.range(of: " +", options: .backwards) else { return (text, []) }
        var held: KeyModifiers = []
        for name in text[range.upperBound...].split(separator: "+") {
            guard let modifier = Audit3KeySpec.modifier(String(name)) else { return (text, []) }
            held.insert(modifier)
        }
        return (String(text[..<range.lowerBound]), held)
    }

    // MARK: Places

    private func point(_ target: String) throws -> CGPoint {
        if target == "dock:" {
            guard let frame = attention.dockItem().flatMap(EditorAX.frame)
            else { throw EditorCheckError.notFound(target) }
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        if target.hasPrefix("tab:") {
            let name = String(target.dropFirst(4))
            let tab = stripTabs().joined().first { ($0.title ?? $0.label ?? "").hasPrefix(name) }
            guard let frame = tab.flatMap(EditorAX.frame) else { throw EditorCheckError.notFound(target) }
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        if target.hasPrefix("ed:") {
            return try textPoint(String(target.dropFirst(3)), in: editorAreas())
        }
        if target.hasPrefix("term:") {
            return try textPoint(String(target.dropFirst(5)), in: terminalAreas())
        }
        if target.hasPrefix("tree:") {
            guard let frame = treeRow(String(target.dropFirst(5))).flatMap(EditorAX.frame) else {
                throw EditorCheckError.notFound(target)
            }
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        if target.hasPrefix("win:") || target.hasPrefix("scr:") {
            let parts = target.dropFirst(4).split(separator: ",").compactMap { Double($0) }
            guard parts.count == 2 else { throw EditorCheckError.notFound(target) }
            if target.hasPrefix("scr:") {
                return CGPoint(x: parts[0], y: parts[1])
            }
            guard let frame = focusedWindow.flatMap(EditorAX.frame) else { throw EditorCheckError.notFound("a window") }
            return CGPoint(
                x: (parts[0] < 0 ? frame.maxX : frame.minX) + parts[0],
                y: (parts[1] < 0 ? frame.maxY : frame.minY) + parts[1]
            )
        }
        let isPrefix = target.hasPrefix("~")
        guard let element = find(isPrefix ? String(target.dropFirst()) : target, prefix: isPrefix),
              let frame = EditorAX.frame(element), frame.width > 0
        else { throw EditorCheckError.notFound(target) }
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    private func textPoint(_ spec: String, in areas: [AXElement]) throws -> CGPoint {
        let side = spec.first
        let text = Self.unescape(side == "<" || side == ">" ? String(spec.dropFirst()) : spec)
        for area in areas {
            guard let value = area.valueText, let range = value.range(of: text, options: .backwards) else { continue }
            let location = value.utf16.distance(from: value.utf16.startIndex, to: range.lowerBound)
            guard let bounds = Self.bounds(of: area, location: location, length: text.utf16.count) else { continue }
            let x = side == "<" ? bounds.minX + 1 : side == ">" ? bounds.maxX - 1 : bounds.midX
            return CGPoint(x: x, y: bounds.midY)
        }
        throw EditorCheckError.notFound("text \(spec)")
    }

    // MARK: The Dock

    private func dropOnDockIcon(_ rest: String) async throws {
        let (app, path) = Self.split(rest)
        try hand.requireHosted()
        let end: CGPoint
        if app == "(copy)" {
            end = try point("dock:")
        } else {
            guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first,
                  let item = AXElement.application(pid: dock.processIdentifier).children.flatMap(\.children)
                      .first(where: { $0.title == app }), let frame = EditorAX.frame(item)
            else { throw EditorCheckError.notFound("\(app) in the Dock") }
            end = CGPoint(x: frame.midX, y: frame.midY)
        }
        let source = try startSource(at: CGPoint(x: 500, y: 200), files: [context.fixture(path)])
        defer { source.process.terminate() }
        let start = CGPoint(x: 530, y: 230)
        guard try await Waiter.until(timeout: Timing.dragSourceStart, {
            WindowLocator.hasWindow(pid: source.process.processIdentifier, over: start)
        }) else { throw EditorCheckError.timedOut("the drag source's panel") }
        try await Waiter.pause(.milliseconds(500))
        try await hand.drag(from: start, to: end, hold: .seconds(3))
        try await Waiter.pause(Self.dockRest)
        context.log("drag source: \(source.output.split(separator: "\n").joined(separator: ", "))")
    }
}
