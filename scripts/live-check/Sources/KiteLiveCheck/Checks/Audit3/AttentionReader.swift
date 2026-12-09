import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// ATTENTION (PLAN-021 track 3): what the attention features show, read through Accessibility only: the sessions
/// board's rows (the card over a project window), the menu bar panel's rows, the terminal tabs' and rail tiles'
/// "needs you" marks, the status item's counts, the Dock badge (the Dock's own item for the copy: read, never pressed)
/// and where the copy's keyboard is.
@MainActor
struct AttentionReader {
    let context: CheckContext

    var menuBar: L2MenuBarDriver {
        L2MenuBarDriver(context: context)
    }

    // MARK: Rows

    /// The board card's session rows, top to bottom: the buttons of the copy's windows (not the menu bar panel) whose
    /// label is a session row's (`MenuBarRowAccessibility`).
    func boardRows() -> [(element: AXElement, row: L2MenuBarRow)] {
        let panel = menuBar.panel
        let windows = context.app.windows.filter { window in panel.map { !CFEqual($0.raw, window.raw) } ?? true }
        let rows = windows.flatMap { window in
            AXSearch.all(AXQuery(role: kAXButtonRole), under: window).compactMap { element in
                Self.row(element.label).map { (element: element, row: $0) }
            }
        }
        return rows.sorted { (EditorAX.frame($0.element)?.minY ?? 0) < (EditorAX.frame($1.element)?.minY ?? 0) }
    }

    func panelRows() -> [(element: AXElement, row: L2MenuBarRow)] {
        guard let panel = menuBar.panel else { return [] }
        return AXSearch.all(AXQuery(role: kAXButtonRole), under: panel)
            .compactMap { element in Self.row(element.label).map { (element: element, row: $0) } }
            .sorted { (EditorAX.frame($0.element)?.minY ?? 0) < (EditorAX.frame($1.element)?.minY ?? 0) }
    }

    /// A session row's label read in English, else in Vietnamese ("Claude Code trong alder, alder-sup, Đang chờ bạn…":
    /// the joiner is put back to English; the state stays as shown).
    static func row(_ label: String?) -> L2MenuBarRow? {
        L2MenuBarRow(label: label) ?? L2MenuBarRow(label: label?.replacingOccurrences(
            of: L2MenuBarLabels.rowAgentJoinerVietnamese, with: L2MenuBarLabels.rowAgentJoiner
        ))
    }

    // MARK: Marks

    /// Every terminal tab button of the copy's windows (panel pills and editor-area terminal tabs: the buttons with
    /// the Close Tab action), with its texts.
    func tabButtons() -> [AXElement] {
        context.app.windows.flatMap { window in
            AXSearch.all(AXQuery(role: kAXButtonRole), under: window).filter { element in
                element.actionNames.contains { V1ActionName.matches($0, V1Labels.closeTabAction) }
            }
        }
    }

    /// How many terminal tabs show "Needs you".
    func needsYouTabs() -> Int {
        tabButtons().filter { AttentionMark.pill([$0.label, $0.valueText, $0.help]) == .needsYou }.count
    }

    /// The rail tiles of every project window, with their values.
    func railTiles() -> [AXElement] {
        context.app.windows.flatMap { window -> [AXElement] in
            guard let rail = AXSearch.first(AXQuery(label: V1Labels.rail), under: window) else { return [] }
            return AXSearch.all(AXQuery(role: kAXButtonRole), under: rail)
        }
    }

    /// How many rail tiles say "a terminal needs you".
    func needsYouTiles() -> Int {
        railTiles().filter { ($0.valueText ?? "").contains(V1Labels.needsYou) }.count
    }

    /// The status item's label ("Kite: 2 AI sessions, 1 needs you").
    var statusLabel: String? {
        menuBar.statusLabel
    }

    // MARK: Dock badge

    static let dockBundleID = "com.apple.dock"
    static let dockStatusAttribute = "AXStatusLabel"

    /// The badge of the copy's Dock item ("" when none); `nil` when the item is not found. Reads the Dock's AX tree.
    func dockBadge() -> String? {
        dockItem().map { $0.string(Self.dockStatusAttribute) ?? "" }
    }

    /// The copy's item in the Dock's AX tree.
    func dockItem() -> AXElement? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: Self.dockBundleID).first
        else { return nil }
        let names = Set([context.identity.displayName, context.identity.bundleName, context.identity.appFolderName])
        let lists = AXElement.application(pid: dock.processIdentifier).children
        for list in lists {
            for item in list.children where names.contains(item.title ?? "") {
                return item
            }
        }
        return nil
    }

    // MARK: Focus

    /// What `AttentionFocusJudge` needs: the copy's focused element and window, and the selected tab buttons there.
    func focusReading() -> AttentionFocusJudge.Reading {
        let focused = context.app.focusedElement
        let isTerminal = focused.map {
            $0.role == kAXTextAreaRole && Audit3Steps.terminalLabels.contains($0.label ?? "")
        } ?? false
        let window = context.app.element(kAXFocusedWindowAttribute)
        let selected = window.map { window in
            AXSearch.all(AXQuery(role: kAXButtonRole), under: window).filter { element in
                element.actionNames.contains { V1ActionName.matches($0, V1Labels.closeTabAction) }
                    && (element.bool(kAXSelectedAttribute) == true || element.valueText == "1")
            }.compactMap(\.label)
        } ?? []
        return AttentionFocusJudge.Reading(
            focusIsTerminal: isTerminal,
            terminalText: isTerminal ? (focused?.valueText ?? "") : "",
            terminalFrame: focused.flatMap(EditorAX.frame),
            windowFrame: window.flatMap(EditorAX.frame),
            selectedTabs: selected,
            boardShows: !boardRows().isEmpty
        )
    }

    /// The cheapest reading polled while timing: whether the keyboard is in a terminal (role and label only).
    func focusIsTerminal() -> Bool {
        guard let focused = context.app.focusedElement else { return false }
        return focused.role == kAXTextAreaRole && Audit3Steps.terminalLabels.contains(focused.label ?? "")
    }

    /// The cheap reading polled while timing: whether the keyboard is in a terminal and that terminal's text.
    func keyboardReading() -> (isTerminal: Bool, text: String) {
        guard let focused = context.app.focusedElement, focused.role == kAXTextAreaRole,
              Audit3Steps.terminalLabels.contains(focused.label ?? "")
        else { return (false, "") }
        return (true, focused.valueText ?? "")
    }
}
