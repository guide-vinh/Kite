import ApplicationServices
import Foundation
import LiveCheckCore

/// Bounded breadth-first search of the copy's Accessibility tree (read-only), and menu bar paths.
@MainActor
enum AXSearch {
    static func first(
        _ query: AXQuery,
        under root: AXElement,
        maxDepth: Int = Limits.axSearchMaxDepth,
        maxNodes: Int = Limits.axSearchMaxNodes
    ) -> AXElement? {
        all(query, under: root, maxDepth: maxDepth, maxNodes: maxNodes, stopAtFirst: true).first
    }

    static func all(
        _ query: AXQuery,
        under root: AXElement,
        maxDepth: Int = Limits.axSearchMaxDepth,
        maxNodes: Int = Limits.axSearchMaxNodes,
        stopAtFirst: Bool = false
    ) -> [AXElement] {
        var found: [AXElement] = []
        var queue: [(AXElement, Int)] = [(root, 0)]
        var visited = 0
        while !queue.isEmpty, visited < maxNodes {
            let (element, depth) = queue.removeFirst()
            visited += 1
            if query.matches(element) {
                found.append(element)
                if stopAtFirst {
                    return found
                }
            }
            if depth < maxDepth {
                queue += element.children.map { ($0, depth + 1) }
            }
        }
        return found
    }

    /// The menu item at a title path from the copy's menu bar, e.g. `["File", "New AI Session"]`. Reading the menu
    /// tree does not open any menu.
    static func menuItem(path: [String], in app: AXElement) -> AXElement? {
        guard let first = path.first, let bar = app.menuBar,
              var current = bar.children.first(where: { $0.title == first }) else { return nil }
        for title in path.dropFirst() {
            let menu = current.children.first { $0.role == kAXMenuRole } ?? current
            guard let next = menu.children.first(where: { $0.title == title }) else { return nil }
            current = next
        }
        return current
    }

    /// Titles of the items of one menu path, in order (`""` for separators), for exploration and order checks.
    static func menuTitles(path: [String], in app: AXElement) -> [String] {
        guard let item = menuItem(path: path, in: app) else { return [] }
        let menu = item.children.first { $0.role == kAXMenuRole } ?? item
        return menu.children.map { $0.title ?? "" }
    }
}
