import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// 43.6: in-sync (Kite engine), "+" until 7 tabs, named t1…t7 (rename action) so menu items can be compared; the
/// window narrowed by `AXSize` to the copy's minimum. Select the last tab (AXPress): the pills wholly left of the
/// strip's viewport are the hidden ones; exactly one overflow button names them ("N more tabs on the left", the "«N"
/// button), and its menu (AXPress) lists their names in order, no divider. Select tab 4: one button names both sides
/// ("L … on the left and R … on the right", the "»N" button with the total) and its menu lists the left names, a
/// divider (an item without a title), the right names. Menus are closed by AXCancel (else Escape). The drawn chevron
/// and number are the catalog's manual part. Cleanup: names cleared, extra tabs closed, the window size put back.
struct T43OverflowSidesCheck: Check {
    let id = "43.6"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let strip = TerminalStrip(driver: t43.terminal)
        var savedSize: CGSize?
        return try await t43.terminal.session(cleanup: {
            await t43.terminal.logging("closing the extra tabs and widening the window") {
                try await strip.closeExtraTabs()
                if let savedSize {
                    try await t43.terminal.resize(t43.terminal.window(), to: savedSize)
                }
                try await t43.clearNames([T43Labels.stripTabName(0)])
            }
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            while try t43.pills().count < Limits.overflowTabCount {
                try await t43.terminal.newTab()
            }
            for index in 0 ..< Limits.overflowTabCount {
                try await t43.rename(index, to: T43Labels.stripTabName(index))
            }
            let window = try t43.terminal.window()
            savedSize = TerminalAX.frame(of: window)?.size
            let narrow = try await t43.terminal.resize(window, to: CGSize(
                width: Limits.narrowestRequestWidth, height: savedSize?.height ?? 0
            ))
            verdict.note("window narrowed to \(Int(narrow.width)) pt")
            try await t43.select(Limits.overflowTabCount - 1)
            try await checkButtons("last tab selected", t43, strip, &verdict)
            try await t43.select(Limits.t43MiddleTab)
            try await checkButtons("middle tab selected", t43, strip, &verdict)
        })
    }

    @MainActor
    private func checkButtons(
        _ moment: String, _ t43: T43Driver, _ strip: TerminalStrip, _ verdict: inout TerminalVerdict
    ) async throws {
        _ = await t43.context.screenshot()
        guard let viewport = strip.viewport().flatMap(TerminalAX.frame(of:)) else {
            verdict.require(false, "\(moment): the strip's viewport", seen: "none")
            return
        }
        let hidden = T43Overflow.hidden(
            strip.pillFrames(),
            viewport: viewport,
            tolerance: Limits.terminalFrameTolerance
        )
        let buttons = try overflowButtons(t43)
        let named = buttons.map { "\"\($0.label)\"" }.joined(separator: ", ")
        let wantsBoth = moment.hasPrefix("middle")
        let sidesOK = wantsBoth ? !hidden.left.isEmpty && !hidden.right.isEmpty : !hidden.left.isEmpty
            && hidden.right.isEmpty
        verdict.require(
            sidesOK,
            "\(moment): pills hidden \(wantsBoth ? "on both sides" : "on the left only")",
            seen: "left \(hidden.left), right \(hidden.right)"
        )
        guard buttons.count == 1, let button = buttons.first else {
            verdict.require(false, "\(moment): one overflow button", seen: buttons.isEmpty ? "none" : named)
            return
        }
        let counts = (button.counts.leading, button.counts.trailing)
        verdict.require(
            counts == (hidden.left.count, hidden.right.count),
            "\(moment): the button names \(hidden.left.count) left and \(hidden.right.count) right", seen: named
        )
        let names = try t43.pills().indices.map(T43Labels.stripTabName)
        let expected = T43Overflow.expectedMenu(
            left: hidden.left.map { names[$0] },
            right: hidden.right.map { names[$0] }
        )
        let items = try await menuTitles(of: button.element, t43)
        verdict.require(items == expected, "\(moment): its menu lists \(expected)", seen: "\(items)")
    }

    @MainActor
    private func overflowButtons(_ t43: T43Driver) throws -> [(
        element: AXElement,
        label: String,
        counts: (leading: Int, trailing: Int)
    )] {
        var seen = Set<String>()
        return try AXSearch.all(AXQuery(), under: t43.terminal.window()).compactMap { element in
            guard let label = element.label, let counts = T43Overflow.counts(label: label) else { return nil }
            // A menu button and an inner element may carry the same label at the same place: one button.
            guard seen.insert("\(label) \(TerminalAX.describe(element))").inserted else { return nil }
            return (element, label, counts)
        }
    }

    /// Opens the button's menu, reads its items' titles ("" for a divider) and closes it again.
    @MainActor
    private func menuTitles(of button: AXElement, _ t43: T43Driver) async throws -> [String] {
        try t43.context.gate.press(button)
        var items: [AXElement] = []
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            items = AXSearch.all(AXQuery(role: kAXMenuItemRole), under: button)
            return !items.isEmpty
        }
        let titles = items.map { $0.title ?? "" }
        if let menu = items.first?.element(kAXParentAttribute) {
            do {
                try t43.context.gate.perform(kAXCancelAction, on: menu)
            } catch InputGateError.accessibilityFailed {
                try await t43.context.gate.send(KeyStroke(.escape))
            }
        }
        try await Waiter.pause(Timing.settleAfterInput)
        return titles
    }
}
