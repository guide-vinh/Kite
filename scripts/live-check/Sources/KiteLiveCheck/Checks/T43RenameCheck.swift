import ApplicationServices
import Foundation
import LiveCheckCore

/// 43.4: in-sync (Kite engine), one tab. (1) A PID-posted double-click on the pill (if it opens no field, that route
/// is left for a person and the "Rename Tab…" action opens it): the field shows the pill's name, wholly selected
/// (`AXSelectedTextRange`). (2) "server" typed, Return: the pill shows "server" (read from its field, Escape).
/// (3) `printf '\033]2;other\007'; sleep …`: the tooltip becomes "other", the pill still shows "server"; ⌃C.
/// (4) `exit`, then the exit bar's Restart (AXPress): a shell answers, still "server". (5) File > Rename Terminal
/// Tab…, field cleared, Return: the automatic title is back (the tooltip's session title by the step 43 rule). (6)
/// "zzz" typed, Escape: unchanged. (7) AXShowMenu >
/// "Rename Tab…", "ctx", Return: "ctx"; the name is cleared again afterwards.
struct T43RenameCheck: Check {
    let id = "43.4"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        return try await t43.terminal.session(cleanup: {
            await t43.terminal.logging("clearing the custom names") {
                try await t43.clearNames([T43Labels.customName, T43Labels.contextMenuName, T43Labels.cancelledName])
            }
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            let automatic = try await t43.displayTitle(0)
            try await openByDoubleClick(t43, automatic: automatic, &verdict)
            try await t43.replaceFieldText(with: T43Labels.customName)
            try await t43.closeField(commit: true)
            try await expectShown(T43Labels.customName, "after Return", t43, &verdict)
            try await oscTitle(t43, &verdict)
            try await restart(t43, &verdict)
            try await t43.rename(0, to: "", by: .fileMenu)
            let back = try t43.automaticTitle(0) ?? automatic
            try await expectShown(back, "after clearing the field (File > Rename Terminal Tab…)", t43, &verdict)
            try await escapeCancels(t43, automatic: back, &verdict)
            try await t43.rename(0, to: T43Labels.contextMenuName, by: .contextMenu)
            try await expectShown(T43Labels.contextMenuName, "after right-click > Rename Tab…", t43, &verdict)
        })
    }

    @MainActor
    private func openByDoubleClick(
        _ t43: T43Driver, automatic: String, _ verdict: inout TerminalVerdict
    ) async throws {
        var field = try await t43.openRenameField(0, by: .doubleClick)
        if field == nil {
            verdict.person("double-click: a PID-posted double-click opened no field; double-click the pill by hand")
            field = try await t43.openRenameField(0, by: .action)
        }
        guard let field else {
            verdict.require(false, "a rename field opens", seen: "none after the double-click and the action")
            throw V1CheckError.notFound("the rename field")
        }
        let (selected, range) = t43.wholeTextSelected(field)
        verdict.require(
            field.valueText == automatic && selected, "the field opens with the name \"\(automatic)\" selected",
            seen: "\"\(field.valueText ?? "")\", \(range)"
        )
    }

    @MainActor
    private func expectShown(
        _ name: String, _ moment: String, _ t43: T43Driver, _ verdict: inout TerminalVerdict
    ) async throws {
        let shown = try await t43.displayTitle(0)
        verdict.require(shown == name, "the tab says \"\(name)\" \(moment)", seen: "\"\(shown)\"")
    }

    /// An OSC 2 title while a `sleep` keeps the prompt hook from replacing it: the tooltip follows, the name stays.
    @MainActor
    private func oscTitle(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws {
        try await t43.workspace.run(
            "\(T43TitleRule.oscCommand(title: T43Labels.oscTitle)); sleep \(Timing.t43TitleHoldArgument)"
        )
        let tooltip = try await t43.waitForTooltip(0) { $0?.hasSuffix(T43Labels.oscTitle) == true }
        verdict.require(
            tooltip?.hasSuffix(T43Labels.oscTitle) == true, "the session title becomes \"\(T43Labels.oscTitle)\"",
            seen: "tooltip \"\(tooltip ?? "none")\""
        )
        try await expectShown(T43Labels.customName, "after the OSC title", t43, &verdict)
        try await t43.workspace.interrupt()
    }

    /// `exit`, then Restart on the exit bar: a new shell answers, the name stays.
    @MainActor
    private func restart(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws {
        try await t43.workspace.run("exit")
        var button: AXElement?
        _ = try await Waiter.until(timeout: Timing.t43RestartWait) {
            button = try TerminalAX.button(T43Labels.restart, under: t43.terminal.window())
            return button != nil
        }
        guard let button else {
            verdict.require(false, "the exit bar's Restart button after exit", seen: "none")
            return
        }
        try t43.context.gate.press(button)
        _ = try await Waiter.until(timeout: Timing.t43RestartWait) {
            try TerminalAX.button(T43Labels.restart, under: t43.terminal.window()) == nil
        }
        let hasTerminal = try await t43.workspace.waitForTerminal()
        let answers = try await hasTerminal ? t43.workspace.shellAnswers(tag: "t43-restart") : false
        verdict.require(answers, "Restart starts a new shell", seen: answers ? "marker shown" : "no shell answer")
        try await expectShown(T43Labels.customName, "after Restart", t43, &verdict)
    }

    @MainActor
    private func escapeCancels(_ t43: T43Driver, automatic: String, _ verdict: inout TerminalVerdict) async throws {
        guard try await t43.openRenameField(0, by: .action) != nil else {
            verdict.require(false, "the rename field opens (for Escape)", seen: "none")
            return
        }
        try await t43.replaceFieldText(with: T43Labels.cancelledName)
        try await t43.closeField(commit: false)
        try await expectShown(automatic, "after typing \"\(T43Labels.cancelledName)\" and Escape", t43, &verdict)
    }
}
