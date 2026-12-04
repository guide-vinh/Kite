import ApplicationServices
import Foundation
import LiveCheckCore

/// IDLEWIN: shared helpers of the `IW.*` checks: menu items found by title anywhere in the copy's menu bar (their key
/// read from the item, so the keymap in force is what is pressed), the copy's open context menu, and steps that record
/// a failed fact and go on. The harness never reads or writes the pasteboard: copy and paste are checked as a round
/// trip inside the copy, whose Debug build copies and pastes on its own named pasteboard (App
/// `LiveCheckHookPolicy.clipboardName`), so the person's clipboard is never touched.
@MainActor
struct IdleWindowSupport {
    let context: CheckContext

    /// How deep menus are searched (menu bar → menu → submenu).
    static let menuDepth = 3
    static let waitForUI: Duration = .seconds(4)

    var app: AXElement {
        context.app
    }

    // MARK: Menus

    /// The first menu bar item titled `title` (or starting with `prefix`), searched through submenus.
    func menuItem(title: String, prefix: Bool = false) -> AXElement? {
        guard let bar = app.menuBar else { return nil }
        return find(in: bar.children, depth: Self.menuDepth) { item in
            guard let text = item.title else { return false }
            return prefix ? text.hasPrefix(title) : text == title
        }
    }

    private func find(in items: [AXElement], depth: Int, _ match: (AXElement) -> Bool) -> AXElement? {
        guard depth > 0 else { return nil }
        for item in items {
            if item.role == kAXMenuItemRole, match(item) {
                return item
            }
            let menus = item.children.filter { $0.role == kAXMenuRole }
            for menu in menus {
                if let found = find(in: menu.children, depth: depth - 1, match) {
                    return found
                }
            }
        }
        return nil
    }

    /// The key of the menu item `title` in the copy's keymap, or `fallback` when the item shows none.
    func key(of title: String, prefix: Bool = false, fallback: KeyStroke) -> KeyStroke {
        let stroke = menuItem(title: title, prefix: prefix).flatMap(EditorAX.keyStroke(of:))
        context.log("menu key of \(title): \(stroke.map(String.init(describing:)) ?? "none, using \(fallback)")")
        return stroke ?? fallback
    }

    /// The copy's open context menu (an `AXMenu` that is not in the menu bar), once it shows.
    func openContextMenu() async throws -> AXElement? {
        var menu: AXElement?
        _ = try await Waiter.until(timeout: Self.waitForUI) {
            menu = app.children.first { $0.role == kAXMenuRole }
                ?? app.windows.lazy.compactMap { EditorAX.first(under: $0) { $0.role == kAXMenuRole } }.first
            return menu != nil
        }
        return menu
    }

    // MARK: Focus

    /// The focused element's role and name, for the log and the facts.
    func focusedDescription() -> String {
        guard let focused = app.focusedElement else { return "nothing focused" }
        return "\(focused.role ?? "?") \(focused.label ?? focused.title ?? focused.string("AXPlaceholderValue") ?? "")"
    }

    /// Waits until an element named `name` shows in one of the copy's windows.
    func waitForElement(named name: String) async throws -> Bool {
        try await Waiter.until(timeout: Self.waitForUI) { hasElement(named: name) }
    }

    func hasElement(named name: String) -> Bool {
        app.windows.contains { EditorAX.first(under: $0) { EditorAX.names($0).contains(name) } != nil }
    }

    // MARK: Steps

    /// Runs one step; a check-level error becomes a failed fact and the next step runs. Idle, focus and abort errors
    /// go on to the runner.
    func step(_ name: String, _ verdict: inout EditorVerdict, _ body: (inout EditorVerdict) async throws -> Void)
        async throws
    {
        do {
            try await body(&verdict)
        } catch where EditorDriver.isCheckLevel(error) || error is V1CheckError {
            verdict.expect(false, "\(name) stopped: \(error.localizedDescription)")
        }
        await AuditBasicSupport(context: context).shot("after \(name)")
    }
}
