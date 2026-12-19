import AppKit
import ApplicationServices
import LiveCheckCore

/// Where a basic step acts: points from targets, text in areas, the Dock drop (split from Audit3Steps+Basics,
/// LINT0121).
extension Audit3Steps {
    func point(_ target: String) throws -> CGPoint {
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
            return try coordinatePoint(target)
        }
        let isPrefix = target.hasPrefix("~")
        guard let element = find(isPrefix ? String(target.dropFirst()) : target, prefix: isPrefix),
              let frame = EditorAX.frame(element), frame.width > 0
        else { throw EditorCheckError.notFound(target) }
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    /// `scr:x,y` is a point on the screen; `win:x,y` one in the focused window, from its far edge when negative.
    private func coordinatePoint(_ target: String) throws -> CGPoint {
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

    func textPoint(_ spec: String, in areas: [AXElement]) throws -> CGPoint {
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

    func dropOnDockIcon(_ rest: String) async throws {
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
