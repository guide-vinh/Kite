import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// B: Settings > Keymap; the filter field ("Search shortcuts") gets "New AI Session": the shortcut table (the scroll
/// area inside the page's scroll area) has exactly one row, which names New AI Session, and the table's frame ends
/// right below that row. The filter is cleared: the table has many rows reaching past its own frame, the table's
/// frame lies inside the page, and the page's content fits the page (the page does not scroll); one PID-posted
/// scroll-wheel event over the table moves its rows while the table's frame (the page) stays put. Rows are read from
/// the table's leaf texts (`TerminalGeometry.rows`). The box's bottom border is drawn, not an AX element.
struct TerminalKeymapCheck: Check {
    let id = "B"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        var verdict = TerminalVerdict()
        let window = try await driver.openSettings()
        let fieldQuery = AXQuery(role: kAXTextFieldRole, label: TerminalLabels.keymapSearchField)
        let field = try await driver.showTab(TerminalLabels.keymapTab, in: window, ready: fieldQuery)
        let filter = TerminalLabels.keymapFilterText
        let route = try await driver.enter(filter, into: field, what: "the Keymap filter") {
            try await Waiter
                .until(timeout: Timing.terminalUIWait) { table(in: window).map(rows(of:)).map(\.count) == 1 }
        }
        verdict.note("filter entered by \(route)")
        _ = await context.screenshot(windowTitle: window.title)
        checkFiltered(window, &verdict)
        verdict.person("the filtered box's bottom border is drawn (not an Accessibility element): see the screenshot")
        _ = try await driver.enter("", into: field, what: "clearing the Keymap filter") {
            try await Waiter
                .until(timeout: Timing.terminalUIWait) { (table(in: window).map(rows(of:))?.count ?? 0) > 1 }
        }
        try await checkUnfiltered(window, context, &verdict)
        try await driver.closeSettings()
        return verdict.outcome
    }

    private func checkFiltered(_ window: AXElement, _ verdict: inout TerminalVerdict) {
        guard let table = table(in: window), let frame = TerminalAX.frame(of: table) else {
            verdict.require(false, "the shortcut table (a scroll area inside the page)", seen: "none")
            return
        }
        let rows = rows(of: table)
        let names = TerminalAX.texts(under: table).joined(separator: " | ")
        verdict.require(
            rows.count == 1 && names.contains(TerminalLabels.keymapFilterText),
            "one row, New AI Session", seen: "\(rows.count) row(s): \(names)"
        )
        if let last = rows.last {
            verdict.require(
                TerminalGeometry.endsRightBelow(
                    boxMaxY: frame.maxY, lastRowMaxY: last.maxY, slack: Limits.keymapBoxSlack
                ),
                "the table ends right below its one row",
                seen: "table \(TerminalGeometry.describe(frame)), row \(TerminalGeometry.describe(last))"
            )
        }
    }

    private func checkUnfiltered(
        _ window: AXElement,
        _ context: CheckContext,
        _ verdict: inout TerminalVerdict
    ) async throws {
        guard let table = table(in: window), let frame = TerminalAX.frame(of: table), let page = page(in: window),
              let pageFrame = TerminalAX.frame(of: page)
        else {
            verdict.require(false, "the table and the page after clearing", seen: "not found")
            return
        }
        let before = rows(of: table)
        let contentBottom = page.children.compactMap(TerminalAX.frame(of:)).map(\.maxY).max() ?? 0
        verdict.require(
            TerminalGeometry.overflows(contentMaxY: before.last?.maxY ?? 0, viewportMaxY: frame.maxY),
            "the table's rows reach past its frame (it scrolls)",
            seen: "\(before.count) rows, last bottom \(Int(before.last?.maxY ?? 0)), table bottom \(Int(frame.maxY))"
        )
        verdict.require(
            !TerminalGeometry.overflows(contentMaxY: contentBottom, viewportMaxY: pageFrame.maxY),
            "the page's content fits the page (it does not scroll)",
            seen: "content bottom \(Int(contentBottom)), page bottom \(Int(pageFrame.maxY))"
        )
        try context.gate.scroll(lines: Limits.stripScrollLines, at: CGPoint(x: frame.midX, y: frame.midY))
        try await Waiter.pause(Timing.stripSettle)
        let after = rows(of: table)
        let tableAfter = TerminalAX.frame(of: table) ?? .zero
        let rowsMoved = (after.first?.minY ?? 0) != (before.first?.minY ?? 0)
        if rowsMoved {
            verdict.require(
                TerminalGeometry.same(frame, tableAfter),
                "a wheel scroll over the table moves its rows, not the page",
                seen: "table \(TerminalGeometry.describe(frame)) → \(TerminalGeometry.describe(tableAfter))"
            )
        } else {
            verdict.person("scrolling the table: a PID-posted wheel event moved nothing; scroll it by hand")
        }
    }

    /// The page: the outermost scroll area of the Settings window.
    private func page(in window: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(role: kAXScrollAreaRole), under: window)
    }

    /// The shortcut table: a scroll area inside the page.
    private func table(in window: AXElement) -> AXElement? {
        guard let page = page(in: window) else { return nil }
        return AXSearch.all(AXQuery(role: kAXScrollAreaRole), under: page).first { !CFEqual($0.raw, page.raw) }
    }

    /// The table's rows, from its leaf elements that carry text.
    private func rows(of table: AXElement) -> [CGRect] {
        let leaves = AXSearch.all(AXQuery(), under: table).filter { element in
            element.children.isEmpty && element.role != kAXScrollBarRole
                && !TerminalAX.ownTexts(element).compactMap(\.self).allSatisfy(\.isEmpty)
        }
        return TerminalGeometry.rows(leaves.compactMap(TerminalAX.frame(of:)))
    }
}
