import ApplicationServices
import Foundation
import LiveCheckCore

/// AB.term (AUDITBASIC, background mode): p1's Kite terminal. Typed Unicode (wide, accented, emoji) echoes back in
/// one piece; colours and wide characters print; 3000 lines leave the last line shown; `clear` empties the view; ⌘T
/// adds a tab whose shell answers; a smaller window gives the shell fewer columns. Screenshots are by window id while
/// covered, so the terminal grid may be blank in them (harness note); the facts are read from the AX text.
struct AuditBasicTerminalCheck: Check {
    let id = "AB.term"
    static let project = "p1"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let kit = AuditBasicSupport(context: context)
        var verdict = EditorVerdict()
        do {
            try await workspace.openKiteProjects([Self.project])
            try await steps(workspace, kit, &verdict)
            await workspace.endSession(stopping: [])
        } catch {
            await workspace.endSession(stopping: [Self.project])
            throw error
        }
        return verdict.outcome
    }

    @MainActor
    private func steps(
        _ workspace: V1Workspace,
        _ kit: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        let typed = "echo AB1 \u{4E2D}\u{6587} vi\u{1EC7}t \u{1F44D} end"
        try await workspace.run(typed)
        let echoed = try await workspace.waitForText { $0.contains("AB1 \u{4E2D}\u{6587} vi\u{1EC7}t \u{1F44D} end\n") }
        verdict.expect(echoed, "typed Unicode echoes back unchanged (wide, Vietnamese, emoji)")
        let printf = #"printf 'AB2 wide:[\344\270\255\346\226\207]| \033[31mred\033[0m \033[1;32mbold\033[0m \033[38;5;208mc256\033[0m \033[38;2;0;128;255mtrue\033[0m|end\n'"#
        try await workspace.run(printf)
        let colours = try await workspace
            .waitForText { $0.contains("AB2 wide:[\u{4E2D}\u{6587}]| red bold c256 true|end") }
        verdict.expect(colours, "colour escapes print the words only, wide chars intact")
        await kit.shot("terminal: Unicode and colours (grid may be blank while covered)")
        try await workspace.run("seq 1 3000; echo AB3-done")
        let scrolled = try await workspace.waitForText { $0.contains("3000\nAB3-done") }
        verdict.expect(scrolled, "after 3000 lines the view shows the last line")
        try await workspace.run("clear")
        let cleared = try await Waiter.until(timeout: .seconds(4)) { !workspace.terminalText.contains("AB3-done") }
        verdict.expect(cleared, "clear empties the view")
        try await newTab(workspace, kit, &verdict)
        try await resize(workspace, kit, &verdict)
    }

    @MainActor
    private func newTab(
        _ workspace: V1Workspace,
        _ kit: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        guard let window = workspace.frontWindow else { return }
        let before = workspace.terminalTabCount(in: window)
        try await workspace.context.gate.send(KeyStroke(.t, [.command]))
        let added = try await Waiter
            .until(timeout: .seconds(5)) { workspace.terminalTabCount(in: window) == before + 1 }
        verdict.expect(added, "⌘T adds a terminal tab (\(before) → \(workspace.terminalTabCount(in: window)))")
        try await kit.pause(.seconds(2))
        await verdict.expect(try workspace.shellAnswers(tag: "ABTAB"), "the new tab's shell answers")
        await kit.shot("second terminal tab")
    }

    @MainActor
    private func resize(
        _ workspace: V1Workspace,
        _ kit: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        guard let window = workspace.frontWindow, let size = EditorAX.frame(window)?.size else { return }
        try await workspace.run("echo AB4 cols=$(tput cols)")
        _ = try await workspace.waitForText { $0.contains("AB4 cols=") && !$0.contains("AB4 cols=$") }
        let wide = Self.cols(after: "AB4 cols=", in: workspace.terminalText)
        guard let smaller = EditorAX.sizeValue(CGSize(width: size.width * 0.7, height: size.height)) else { return }
        try workspace.context.gate.setAttribute(kAXSizeAttribute, to: smaller, on: window)
        try await kit.pause(.seconds(2))
        try await workspace.run("echo AB5 cols=$(tput cols)")
        _ = try await workspace.waitForText { $0.contains("AB5 cols=") && !$0.contains("AB5 cols=$") }
        let narrow = Self.cols(after: "AB5 cols=", in: workspace.terminalText)
        verdict.expect(
            (narrow ?? 0) > 0 && (narrow ?? 0) < (wide ?? 0),
            "a narrower window gives the shell fewer columns (\(String(describing: wide)) → \(String(describing: narrow)))"
        )
        await kit.shot("narrower window")
        if let back = EditorAX.sizeValue(size) {
            try workspace.context.gate.setAttribute(kAXSizeAttribute, to: back, on: window)
        }
        try await kit.pause(.seconds(3))
        verdict.expect(workspace.context.copyIsAlive, "the copy still runs 3 s after the window size is put back")
    }

    static func cols(after marker: String, in text: String) -> Int? {
        guard let range = text.range(of: marker, options: .backwards) else { return nil }
        return Int(text[range.upperBound...].prefix { $0.isNumber })
    }
}
