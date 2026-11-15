import ApplicationServices
import Foundation
import UX1CheckCore

/// Cheap probes for timed clicks: walk only the strip or the list instead of the whole window.
extension Live {
    /// The smallest ancestor of the "+" button whose subtree holds every pill.
    func stripScope() throws -> AXUIElement {
        let full = try strip()
        let nodes = full.snapshot.nodes
        guard let plus = UIFinders.first(nodes, label: UILabels.newTab, role: "AXButton") else {
            throw Blocked(description: "the \"\(UILabels.newTab)\" button is not in the AX tree")
        }
        var candidate = nodes[plus].parent
        while let index = candidate {
            if full.pills
                .allSatisfy({ isDescendant($0, of: index, in: nodes) })
            {
                return full.snapshot.elements[index]
            }
            candidate = nodes[index].parent
        }
        throw Blocked(description: "no AX container holds the strip")
    }

    /// The selected pill, read from the strip scope only.
    func selectedPill(in scope: AXUIElement) -> Int? {
        let snap = AXReader.snapshot(of: scope)
        guard let plus = snap.frame(UIFinders.first(snap.nodes, label: UILabels.newTab, role: "AXButton"))
        else { return nil }
        return Strip(snapshot: snap, newTab: plus, pills: UIFinders.pills(snap.nodes, newTab: plus)).selected
    }

    /// The list (outline or table) that shows `name`.
    func listScope(showing name: String) throws -> AXUIElement {
        let found = try row(name)
        let nodes = found.snapshot.nodes
        for role in ["AXOutline", "AXTable", "AXList"] {
            if let list = UIFinders
                .ancestor(nodes, of: found.index, role: role)
            {
                return found.snapshot.elements[list]
            }
        }
        throw Blocked(description: "the row \(name) is in no AX list")
    }

    /// The Changes section of `name`, read from the list scope only (nil = not listed).
    func section(of name: String, in scope: AXUIElement) -> String? {
        let snap = AXReader.snapshot(of: scope)
        guard let index = UIFinders.row(snap.nodes, showing: name),
              let frame = snap.nodes[index].frame else { return nil }
        return UIFinders.section(snap.nodes, ofRowAt: frame)
    }

    /// Whether row `name` is selected, read from the list scope only.
    func isRowSelected(_ name: String, in scope: AXUIElement) -> Bool {
        let snap = AXReader.snapshot(of: scope)
        return UIFinders.row(snap.nodes, showing: name).map { snap.nodes[$0].selected == true } ?? false
    }

    func isDescendant(_ index: Int, of ancestor: Int, in nodes: [AXNode]) -> Bool {
        var current: Int? = index
        while let node = current {
            if node == ancestor {
                return true
            }
            current = nodes[node].parent
        }
        return false
    }
}
