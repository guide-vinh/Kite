import CoreGraphics
import Foundation

/// Finds the copy's controls in an AX snapshot (pure: tested on synthetic snapshots in `--self-test`).
public enum UIFinders {
    /// The first element with this exact label (any role when `role` is nil).
    public static func first(_ nodes: [AXNode], label: String, role: String? = nil) -> Int? {
        nodes.indices.first { nodes[$0].label == label && (role == nil || nodes[$0].role == role) }
    }

    /// Whether any element's label or value contains `fragment`.
    public static func contains(_ nodes: [AXNode], text fragment: String) -> Bool {
        nodes.contains { $0.label.contains(fragment) || ($0.value ?? "").contains(fragment) }
    }

    /// Terminal pills: buttons on the "+" button's row, left of it, wider than two icon buttons; status icons and
    /// close buttons excluded. Sorted left to right.
    public static func pills(_ nodes: [AXNode], newTab: CGRect) -> [Int] {
        let excluded = UILabels.pillStatusLabels.union([UILabels.closeTab, UILabels.newTab, UILabels.newAISession])
        return nodes.indices.filter { index in
            let node = nodes[index]
            guard node.role == "AXButton" || node.role == "AXRadioButton", let frame = node.frame else { return false }
            return !excluded.contains(node.label) && frame.midY >= newTab.minY && frame.midY <= newTab.maxY
                && frame.maxX <= newTab.minX + Limits.frameTolerance && frame.width >= 2 * newTab.width
        }
        .sorted { (nodes[$0].frame?.minX ?? 0) < (nodes[$1].frame?.minX ?? 0) }
    }

    /// The index (into `pills`) of the selected pill, nil when no pill reports AX selection.
    public static func selectedPill(_ nodes: [AXNode], pills: [Int]) -> Int? {
        pills.firstIndex { nodes[$0].selected == true }
    }

    /// A pill's close button: a "Close Tab" button whose centre is inside the pill.
    public static func closeButton(_ nodes: [AXNode], inside pill: CGRect) -> Int? {
        nodes.indices.first { index in
            guard nodes[index].label == UILabels.closeTab, let frame = nodes[index].frame else { return false }
            return pill.contains(CGPoint(x: frame.midX, y: frame.midY))
        }
    }

    /// The first element of `role` whose centre lies inside `rect` and whose label is `label`.
    public static func element(_ nodes: [AXNode], label: String, role: String, inside rect: CGRect) -> Int? {
        nodes.indices.first { index in
            guard nodes[index].label == label, nodes[index].role == role, let frame = nodes[index].frame else {
                return false
            }
            return rect.insetBy(dx: -Limits.frameTolerance, dy: -Limits.frameTolerance)
                .contains(CGPoint(x: frame.midX, y: frame.midY))
        }
    }

    /// The editor tab of `file` and whether it is the preview tab (`EditorTabLabel`: "<name>, preview"; a permanent
    /// tab is the bare name, an edited one "<name>, edited").
    public static func editorTab(_ nodes: [AXNode], file: String) -> (index: Int, isPreview: Bool)? {
        nodes.indices.first { index in
            nodes[index].role == "AXButton"
                && [file, file + ", preview", file + ", edited"].contains(nodes[index].label)
        }.map { ($0, nodes[$0].label == file + ", preview") }
    }

    /// The nearest ancestor of `index` with `role`.
    public static func ancestor(_ nodes: [AXNode], of index: Int, role: String) -> Int? {
        var current = nodes[index].parent
        while let candidate = current {
            if nodes[candidate].role == role {
                return candidate
            }
            current = nodes[candidate].parent
        }
        return nil
    }

    /// A list row (file tree or Changes) showing `name`: the AXRow above a text element with that exact word, or
    /// above an element whose label starts with "name," (a Changes row's combined label "name, folder, status").
    public static func row(_ nodes: [AXNode], showing name: String) -> Int? {
        for index in nodes.indices {
            let words = nodes[index].words
            guard words == name || words.hasPrefix(name + ",") else { continue }
            if let row = ancestor(nodes, of: index, role: "AXRow") {
                return row
            }
        }
        return nil
    }

    /// The Changes section a row sits in: the nearest section header above it ("Staged" or "Changes").
    public static func section(_ nodes: [AXNode], ofRowAt rowFrame: CGRect) -> String? {
        let headers = nodes.compactMap { node -> (String, CGFloat)? in
            guard node.role == "AXStaticText", let frame = node.frame else { return nil }
            let words = node.words
            guard words == UILabels.stagedSection || words == UILabels.changesSection else { return nil }
            return frame.maxY <= rowFrame.minY + Limits.frameTolerance ? (words, frame.maxY) : nil
        }
        return headers.max { $0.1 < $1.1 }?.0
    }

    /// The vertical scroll bar of the scroll area that contains element `index` (its numeric AX value, 0…1).
    public static func verticalScrollValue(_ nodes: [AXNode], around index: Int) -> Double? {
        guard let area = ancestor(nodes, of: index, role: "AXScrollArea") else { return nil }
        return nodes.indices.first { candidate in
            nodes[candidate].parent == area && nodes[candidate].role == "AXScrollBar"
                && (nodes[candidate].frame.map { $0.height > $0.width } ?? false)
        }.flatMap { nodes[$0].numericValue }
    }
}
