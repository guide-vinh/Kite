import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The git side of a project window for F and J: the sidebar's Changes chip, the commit message field
/// ("Commit message", an `NSTextView`), the Amend toggle (value 0/1) and the window's size.
extension EditorDriver {
    /// Shows the sidebar's Changes list (its chip is "Changes" or "Changes (n)"). `requiringCommitField: false` (a
    /// folder that is not a repository shows a notice, no commit field) only presses the chip.
    func showChanges(in project: String, requiringCommitField: Bool = true) async throws {
        guard commitField(in: project) == nil else { return }
        var chip: AXElement?
        _ = try await Waiter.until(timeout: EditorTiming.projectContentWait) {
            chip = try changesChip(in: project)
            return chip != nil
        }
        guard let chip else {
            let outline = WindowOutline(context: context)
                .record(projectWindow(project), reason: "sidebar chip \(EditorLabels.changesTab)")
            throw EditorCheckError.notFound("sidebar chip \(EditorLabels.changesTab) in \(project); \(outline)")
        }
        try gate.press(chip)
        guard requiringCommitField else { return }
        guard try await Waiter.until(timeout: EditorTiming.uiWait, { commitField(in: project) != nil }) else {
            throw EditorCheckError.timedOut("the commit message field of \(project)")
        }
    }

    /// The navigator draws its row twice for `ViewThatFits` (regular and compact, `SidebarNavigatorView`, step 47);
    /// the first "Changes" found need not be the pressable chip, so every match is tried in order.
    private func changesChip(in project: String) throws -> AXElement? {
        let matches = try EditorAX.all(under: requireWindow(project)) { element in
            [element.title, element.label].compactMap(\.self).contains { $0.hasPrefix(EditorLabels.changesTab) }
        }
        return matches.lazy.compactMap(pressable).first
    }

    /// The element itself when it can be pressed, else its nearest pressable ancestor (a chip's label text).
    func pressable(_ element: AXElement) -> AXElement? {
        if element.actionNames.contains(kAXPressAction) {
            return element
        }
        var current = element.element(kAXParentAttribute)
        var steps = 0
        while let candidate = current, steps < EditorLimits.windowSearchDepth {
            if candidate.actionNames.contains(kAXPressAction) {
                return candidate
            }
            current = candidate.element(kAXParentAttribute)
            steps += 1
        }
        return nil
    }

    func commitField(in project: String) -> AXElement? {
        projectWindow(project).flatMap { window in
            EditorAX.first(under: window) { $0.role == kAXTextAreaRole && $0.label == EditorLabels.commitMessage }
        }
    }

    func requireCommitField(in project: String) throws -> AXElement {
        guard let field = commitField(in: project) else {
            throw EditorCheckError.notFound("commit message field of \(project)")
        }
        return field
    }

    /// The Amend toggle: named Amend, with the value 0 or 1 (the card's Amend button has no value).
    func amendToggle(in project: String) -> AXElement? {
        projectWindow(project).flatMap { window in
            EditorAX.first(under: window) { element in
                EditorAX.names(element).contains(EditorLabels.amend) && ["0", "1"].contains(element.valueText ?? "")
            }
        }
    }

    /// The card's Amend button (named Amend, no 0/1 value), shown under "Amend the last commit?".
    func amendConfirmButton(in project: String) -> AXElement? {
        projectWindow(project).flatMap { window in
            EditorAX.first(under: window) { element in
                element.role == kAXButtonRole && EditorAX.names(element).contains(EditorLabels.amend)
                    && !["0", "1"].contains(element.valueText ?? "")
            }
        }
    }

    /// Clears the commit message as a person would: select all of it by AX, then Delete.
    func clearCommitField(in project: String) async throws {
        let field = try requireCommitField(in: project)
        let length = field.valueText?.utf16.count ?? 0
        guard length > 0, let range = EditorAX.rangeValue(NSRange(location: 0, length: length)) else { return }
        try gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: field)
        try gate.setAttribute(kAXSelectedTextRangeAttribute, to: range, on: field)
        try await gate.send(KeyStroke(.delete))
        _ = try await Waiter.until(timeout: EditorTiming.uiWait) { commitField(in: project)?.valueText == "" }
    }

    /// Sets the project window's size by AX (`AXSize`); the copy clamps it to its minimum. The frame afterwards.
    func resizeWindow(_ project: String, to size: CGSize) async throws -> CGRect? {
        let window = try requireWindow(project)
        guard let value = EditorAX.sizeValue(size) else { throw EditorCheckError.notFound("a size value") }
        try gate.setAttribute(kAXSizeAttribute, to: value, on: window)
        try await Waiter.pause(Timing.settleAfterInput)
        return projectWindow(project).flatMap(EditorAX.frame)
    }
}
