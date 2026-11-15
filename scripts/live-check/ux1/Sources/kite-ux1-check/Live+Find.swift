import ApplicationServices
import CoreGraphics
import Foundation
import UX1CheckCore

/// The terminal tab strip as AX shows it.
struct Strip {
    let snapshot: AXSnapshot
    let newTab: CGRect
    let pills: [Int]

    var count: Int {
        pills.count
    }

    func frame(_ pill: Int) -> CGRect? {
        snapshot.frame(pills[pill])
    }

    var selected: Int? {
        UIFinders.selectedPill(snapshot.nodes, pills: pills)
    }
}

/// Finding the copy's controls in the main window (throws `Blocked` with what was missing).
extension Live {
    func strip() throws -> Strip {
        let snap = snapshot()
        guard let plus = snap.frame(UIFinders.first(snap.nodes, label: UILabels.newTab, role: "AXButton")) else {
            throw Blocked(description: "the terminal strip's \"\(UILabels.newTab)\" button is not in the AX tree")
        }
        return Strip(snapshot: snap, newTab: plus, pills: UIFinders.pills(snap.nodes, newTab: plus))
    }

    func pillCount() -> Int? {
        try? strip().count
    } // try?: a missing strip reads as "no count" (nil)

    /// At least `count` tabs, opened with the New Terminal Tab action.
    func ensureTabs(_ count: Int) throws {
        var strip = try strip()
        while strip.count < count {
            let before = strip.count
            try menu(UILabels.Menu.newTerminalTab)
            guard waitFor(Timing.gitTimeout, { (pillCount() ?? 0) > before }) != nil else {
                throw Blocked(description: "New Terminal Tab did not add a pill (have \(before))")
            }
            strip = try self.strip()
        }
    }

    /// A non-selected pill's index, preferring one in the middle.
    func nonSelectedPill(_ strip: Strip) throws -> Int {
        guard let selected = strip.selected else {
            throw Blocked(description: "no pill reports AX selection, so \"selected\" cannot be judged")
        }
        guard let other = strip.pills.indices.filter({ $0 != selected }).sorted(by: {
            abs($0 - strip.count / 2) < abs($1 - strip.count / 2)
        }).first else { throw Blocked(description: "only one terminal tab") }
        return other
    }

    func tile(_ project: String) throws -> CGRect {
        let snap = snapshot()
        guard let frame = snap.frame(UIFinders.first(snap.nodes, label: project, role: "AXButton")) else {
            throw Blocked(description: "rail tile \(project) not found")
        }
        return frame
    }

    func textArea(_ label: String) throws -> (element: AXUIElement, node: AXNode) {
        let snap = snapshot()
        guard let index = UIFinders.first(snap.nodes, label: label, role: "AXTextArea") else {
            throw Blocked(description: "no text area labelled \"\(label)\" in the shown project")
        }
        return (snap.elements[index], snap.nodes[index])
    }

    /// The current AX value of the shown text area with this label (nil when absent or unreadable).
    func textValue(_ label: String) -> String? {
        (try? textArea(label))?.node.value // try?: absent means "no value", which the rules treat as not reached
    }

    func row(_ name: String) throws -> (frame: CGRect, node: AXNode, snapshot: AXSnapshot, index: Int) {
        let snap = snapshot()
        guard let index = UIFinders.row(snap.nodes, showing: name), let frame = snap.nodes[index].frame else {
            throw Blocked(description: "no list row showing \(name)")
        }
        return (frame, snap.nodes[index], snap, index)
    }

    func section(of name: String) -> String? {
        guard let found = try? row(name) else { return nil } // try?: "not listed" is an answer here
        return UIFinders.section(found.snapshot.nodes, ofRowAt: found.frame)
    }

    func isShowing(_ label: String) -> Bool {
        UIFinders.first(snapshot().nodes, label: label) != nil
    }

    func showsText(_ fragment: String) -> Bool {
        UIFinders.contains(snapshot().nodes, text: fragment)
    }

    /// Opens `file` from the tree (single click opens the preview tab) and waits for the editor.
    func openInEditor(_ file: String) throws {
        let found = try row(file)
        try click(found.frame)
        guard waitFor(Timing.gitTimeout, { textValue(FocusClassifier.editorLabel) != nil }) != nil else {
            throw Blocked(description: "the editor did not show \(file)")
        }
    }

    /// Clicks into a text area near its top left (on text), so the click places a caret there.
    func clickInto(_ label: String) throws {
        let area = try textArea(label)
        guard let frame = area.node.frame else { throw Blocked(description: "\(label) has no frame") }
        let point = CGPoint(
            x: frame.minX + min(frame.width / 2, Limits.textClickInsetX),
            y: frame.minY + min(frame.height / 2, Limits.textClickInsetY)
        )
        try input.move(to: point)
        pause(Timing.sweepStep)
        try input.click(at: point)
        pause(Timing.shortSettle)
    }
}
