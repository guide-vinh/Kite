import CoreGraphics
import Foundation
import UX1CheckCore

/// The AX finders on synthetic snapshots (shaped like the app's: SwiftUI buttons with labels, List rows, headers).
enum SelfTestFinders {
    static func button(
        _ label: String,
        _ x: CGFloat,
        _ width: CGFloat,
        selected: Bool? = nil,
        y: CGFloat = 400
    ) -> AXNode {
        AXNode(
            role: "AXButton",
            description: label,
            frame: CGRect(x: x, y: y, width: width, height: 24),
            selected: selected
        )
    }

    /// A strip: two pills (second selected) with a close button and a status icon each, then "+", sparkle, a rail tile.
    static let strip: [AXNode] = [
        AXNode(role: "AXGroup"),
        button("zsh — beta", 200, 140, selected: false),
        button("Close Tab", 320, 16),
        button("server, zsh", 344, 160, selected: true),
        button("Claude running", 350, 14),
        button(UILabels.newTab, 510, 24),
        button(UILabels.newAISession, 538, 24),
        button("alpha-notes", 4, 36, y: 404),
        button("far below", 100, 140, y: 700),
    ]

    /// A Changes list: Staged header, one staged row, Changes header, two rows (labels as `GitChangeRow`).
    static let changes: [AXNode] = [
        AXNode(role: "AXScrollArea"),
        AXNode(role: "AXOutline", parent: 0),
        AXNode(role: "AXStaticText", value: "Staged", frame: CGRect(x: 0, y: 100, width: 200, height: 20), parent: 1),
        AXNode(role: "AXRow", frame: CGRect(x: 0, y: 120, width: 200, height: 22), parent: 1),
        AXNode(
            role: "AXCell",
            description: "change-one.txt, Modified",
            frame: CGRect(x: 0, y: 120, width: 200, height: 22),
            parent: 3
        ),
        AXNode(role: "AXStaticText", value: "Changes", frame: CGRect(x: 0, y: 150, width: 200, height: 20), parent: 1),
        AXNode(role: "AXRow", frame: CGRect(x: 0, y: 170, width: 200, height: 22), selected: true, parent: 1),
        AXNode(
            role: "AXCell",
            description: "change-two.txt, Modified",
            frame: CGRect(x: 0, y: 170, width: 200, height: 22),
            parent: 6
        ),
        AXNode(role: "AXButton", description: "Stage", frame: CGRect(x: 170, y: 173, width: 16, height: 16), parent: 7),
        AXNode(role: "AXScrollBar", value: "0.25", frame: CGRect(x: 200, y: 100, width: 12, height: 300), parent: 0),
        AXNode(role: "AXRow", frame: CGRect(x: 0, y: 200, width: 200, height: 22), parent: 1),
        AXNode(role: "AXStaticText", value: "page-040.md", parent: 10),
    ]

    static let cases: [SelfTest.Case] = [
        .init(name: "pills: on the + row, left of it, wide; status icons, close, rail tiles excluded") { f in
            guard let plus = strip[5].frame else { return f.append("no plus") }
            let pills = UIFinders.pills(strip, newTab: plus)
            expect(pills == [1, 3], "pills \(pills)", &f)
            expect(UIFinders.selectedPill(strip, pills: pills) == 1, "second pill selected", &f)
        },
        .init(name: "a pill's close button is the Close Tab inside it") { f in
            guard let first = strip[1].frame, let second = strip[3].frame else { return f.append("frames") }
            expect(UIFinders.closeButton(strip, inside: first) == 2, "first pill's ×", &f)
            expect(UIFinders.closeButton(strip, inside: second) == nil, "no × in the second", &f)
        },
        .init(name: "rows: found by file name (combined Changes label or tree text), section by nearest header") { f in
            expect(UIFinders.row(changes, showing: "change-two.txt") == 6, "changes row", &f)
            expect(UIFinders.row(changes, showing: "page-040.md") == 10, "tree-style row", &f)
            expect(UIFinders.row(changes, showing: "change") == nil, "no prefix match without the comma", &f)
            guard let staged = changes[3].frame, let unstaged = changes[6].frame else { return f.append("frames") }
            expect(UIFinders.section(changes, ofRowAt: staged) == "Staged", "staged row", &f)
            expect(UIFinders.section(changes, ofRowAt: unstaged) == "Changes", "unstaged row", &f)
        },
        .init(name: "a row's Stage button, the list scroll value, labels") { f in
            guard let row = changes[6].frame else { return f.append("frame") }
            expect(UIFinders.element(changes, label: "Stage", role: "AXButton", inside: row) == 8, "stage button", &f)
            expect(UIFinders.verticalScrollValue(changes, around: 7) == 0.25, "scroll value", &f)
            expect(UIFinders.ancestor(changes, of: 8, role: "AXOutline") == 1, "ancestor", &f)
            expect(UIFinders.contains(changes, text: "Modified"), "contains", &f)
            expect(AXNode(role: "AXButton", title: "T", description: "").label == "T", "empty description skipped", &f)
        },
        .init(name: "editor tab: preview vs permanent from its AX label (EditorTabLabel)") { f in
            let tabs = [AXNode(role: "AXRow", description: "a.md"), button("a.md, preview", 0, 80),
                        button("b.md", 90, 80), button("c.md, edited", 180, 80)]
            expect(UIFinders.editorTab(tabs, file: "a.md").map { $0.index == 1 && $0.isPreview } == true, "preview", &f)
            expect(UIFinders.editorTab(tabs, file: "b.md").map { !$0.isPreview } == true, "permanent", &f)
            expect(UIFinders.editorTab(tabs, file: "c.md").map { !$0.isPreview } == true, "edited = pinned", &f)
            expect(UIFinders.editorTab(tabs, file: "d.md") == nil, "absent", &f)
        },
    ]
}
