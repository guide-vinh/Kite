import Foundation
import LiveCheckCore

/// Text dump of an Accessibility subtree (read-only), one element per line, indented by depth:
/// `role [subrole] title="…" label="…" id="…" value="…" actions=[…]`. For later Peers exploring the copy's UI.
/// `values: false` leaves every `AXValue` out (an outline for evidence files: no terminal or file text). An
/// `AXChildren` read that gave no answer is named on its line (`children=cannotComplete (-25204)`, LC8), so an empty
/// element and one that did not answer differ.
@MainActor
enum AXTreeDump {
    static func dump(
        _ root: AXElement,
        maxDepth: Int = Limits.axDumpMaxDepth,
        maxNodes: Int = Limits.axSearchMaxNodes,
        values: Bool = true
    ) -> String {
        var lines: [String] = []
        var budget = maxNodes
        visit(root, depth: 0, limits: (maxDepth, values), budget: &budget, lines: &lines)
        if budget <= 0 {
            lines.append("… stopped after \(maxNodes) elements")
        }
        return lines.joined(separator: "\n")
    }

    private static func visit(
        _ element: AXElement,
        depth: Int,
        limits: (maxDepth: Int, values: Bool),
        budget: inout Int,
        lines: inout [String]
    ) {
        guard budget > 0 else { return }
        budget -= 1
        let children = element.childrenReading
        var line = String(repeating: "  ", count: depth) + describe(element, values: limits.values)
        if let note = AXErrorText.childrenNote(code: children.error.rawValue) {
            line += " " + note
        }
        lines.append(line)
        guard depth < limits.maxDepth else { return }
        for child in children.elements {
            visit(child, depth: depth + 1, limits: limits, budget: &budget, lines: &lines)
        }
    }

    static func describe(_ element: AXElement, values: Bool = true) -> String {
        var parts = [element.role ?? "?"]
        if let subrole = element.subrole {
            parts.append("[\(subrole)]")
        }
        let fields: [(String, String?)] = [
            ("title", element.title), ("label", element.label), ("id", element.identifier),
            ("value", values ? element.valueText : nil),
        ]
        for (name, value) in fields {
            if let value, !value.isEmpty {
                parts.append("\(name)=\"\(shortened(value))\"")
            }
        }
        let actions = element.actionNames
        if !actions.isEmpty {
            parts.append("actions=[\(actions.joined(separator: ","))]")
        }
        return parts.joined(separator: " ")
    }

    private static func shortened(_ text: String) -> String {
        let single = text.replacingOccurrences(of: "\n", with: "⏎")
        guard single.count > Limits.axDumpMaxValueLength else { return single }
        return String(single.prefix(Limits.axDumpMaxValueLength)) + "…"
    }
}
