import ApplicationServices
import Foundation
import LiveCheckCore

/// LF.chatsend (CHATSEND, `--mode background`): the Chat composer sends into the tab's own session. `ChatSendSetup`
/// points the copy at a fixture Claude Code folder, starts the claude stub in p1 (paste cue: bracketed paste on, its
/// input echoed with marks) and writes its pid record and transcript. The Chat control (AXPress) opens the Chat; the
/// message is typed through the copy's command channel into the composer, which has the keyboard; the stub's echo must
/// read as one bracketed paste then one Return. The pid record's status then drives the Stop button and the waiting
/// notice, and Stop (AXPress) must end the stub with its Esc. Screenshots of each state and of a narrow window.
struct ChatSendCheck: Check {
    let id = "LF.chatsend"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let setup = ChatSendSetup(context: context, workspace: workspace)
        do {
            try await setup.prepare()
            let outcome = try await drive(context, workspace, setup)
            await workspace.endSession(stopping: [])
            await setup.cleanUp()
            return outcome
        } catch {
            setup.quitStub()
            await workspace.endSession(stopping: [])
            await setup.cleanUp()
            throw error
        }
    }

    @MainActor
    private func drive(
        _ context: CheckContext, _ workspace: V1Workspace, _ setup: ChatSendSetup
    ) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        let screen = ChatSendScreen(workspace: workspace)
        let pid = try await setup.startStub()
        try setup.writeTranscript(sent: false)
        try setup.writeSession(pid: pid, status: .idle)
        guard try await open(context, screen, &verdict) else {
            setup.quitStub()
            return verdict.outcome
        }
        try await send(context, workspace, screen, setup, &verdict)
        try await image(context, workspace, screen, &verdict)
        try await states(context, screen, setup, pid: pid, &verdict)
        try await narrow(context, workspace)
        try await stop(context, workspace, screen, setup, pid: pid, &verdict)
        return verdict.outcome
    }

    /// The Chat control opens the Chat; the composer shows with the keyboard, under the transcript's prompt. Also
    /// IW.chatdrop's opening.
    @MainActor
    func open(
        _ context: CheckContext, _ screen: ChatSendScreen, _ verdict: inout TerminalVerdict
    ) async throws -> Bool {
        let enabled = try await Waiter.until(timeout: Timing.liveFreeChatWait) { screen.toggle?.isEnabled == true }
        verdict.require(enabled, "the Chat control is enabled on the stub's tab", seen: enabled ? "enabled" : "off")
        guard enabled, let toggle = screen.toggle else { return false }
        try context.gate.press(toggle)
        let shown = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.composer != nil && screen.mentions(ChatSendFixture.earlierPrompt)
        }
        verdict.require(shown, "the Chat shows the transcript with the composer under it", seen: screen.readout)
        guard shown else {
            context.log("texts in the window: \(screen.texts.suffix(Limits.chatSendLoggedTexts))")
            return false
        }
        let focused = try await Waiter.until(timeout: Timing.chatSendWait) { screen.composerIsFocused }
        verdict.require(focused, "opening the Chat gives the composer the keyboard", seen: screen.focusReadout)
        context.resultScreenshot = await context.screenshot()
        return focused
    }

    /// Two lines typed with ⇧↩ between them, sent with ↩: the stub reads one paste holding both, then one Return.
    @MainActor
    private func send(
        _ context: CheckContext, _ workspace: V1Workspace, _ screen: ChatSendScreen, _ setup: ChatSendSetup,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try await context.gate.type(ChatSendFixture.firstLine)
        try await context.gate.send(KeyStroke(.returnKey, [.shift]))
        try await context.gate.type(ChatSendFixture.secondLine)
        let drafted = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.composer?.valueText == ChatSendFixture.message
        }
        verdict.require(drafted, "⇧↩ adds a line in the composer", seen: screen.composer?.valueText ?? "no composer")
        _ = await context.screenshot()
        try await context.gate.send(KeyStroke(.returnKey))
        let emptied = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.composer?.valueText?.isEmpty ?? false
        }
        verdict.require(emptied, "the composer empties after the send", seen: screen.composer?.valueText ?? "none")
        try await showTerminal(context, screen) // A pane over the whole area hides the terminal's text from AX.
        let expected = StubPasteEcho.expected(lines: [ChatSendFixture.firstLine, ChatSendFixture.secondLine])
        let received = try await workspace.waitForText(timeout: Timing.chatSendWait) {
            StubPasteEcho.events(in: $0) == expected
        }
        let seen = StubPasteEcho.events(in: workspace.terminalText).map { "\($0)" }.joined(separator: " ")
        verdict.require(received, "↩ sends one bracketed paste with both lines, then one Return", seen: seen)
        if !received {
            context.log("terminal text: \(workspace.terminalText.suffix(Limits.chatSendLoggedCharacters))")
        }
        try setup.writeTranscript(sent: true)
        try await reopen(context, screen)
        let listed = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.mentions(ChatSendFixture.secondLine) && !screen.mentions(ChatSendFixture.sending)
        }
        verdict.require(listed, "the prompt shows from the transcript and \"Sending…\" is gone", seen: screen.readout)
    }

    /// The pid record's status: busy shows Stop, waiting for a permission prompt shows the notice.
    @MainActor
    private func states(
        _ context: CheckContext, _ screen: ChatSendScreen, _ setup: ChatSendSetup, pid: Int32,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try setup.writeSession(pid: pid, status: .busy)
        let working = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.button(ChatSendFixture.stopButton) != nil
        }
        verdict.require(working, "a busy session shows the Stop button", seen: working ? "Stop shown" : "no Stop")
        _ = await context.screenshot()
        try setup.writeSession(pid: pid, status: .waitingForPermission)
        let waiting = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.mentions(ChatSendFixture.waitingNotice) && screen.button(ChatSendFixture.showTerminalButton) != nil
        }
        verdict.require(waiting, "a permission prompt shows the waiting notice", seen: waiting ? "shown" : "no notice")
        let noStop = screen.button(ChatSendFixture.stopButton) == nil
        verdict.require(noStop, "no Stop while waiting for a choice", seen: noStop ? "none" : "Stop shown")
        _ = await context.screenshot()
    }

    /// A narrow window (the Chat covers the terminal area): screenshot, then the width before.
    @MainActor
    private func narrow(_ context: CheckContext, _ workspace: V1Workspace) async throws {
        guard let window = workspace.frontWindow, let before = TerminalAX.frame(of: window)?.size else { return }
        try resize(context, window, to: CGSize(width: CGFloat(Limits.chatSendNarrowWidth), height: before.height))
        try await Waiter.pause(Timing.stripSettle)
        _ = await context.screenshot()
        try resize(context, window, to: before)
    }

    /// Stop (AXPress) while busy sends Esc: the stub ends.
    @MainActor
    private func stop(
        _ context: CheckContext, _ workspace: V1Workspace, _ screen: ChatSendScreen, _ setup: ChatSendSetup,
        pid: Int32, _ verdict: inout TerminalVerdict
    ) async throws {
        try setup.writeSession(pid: pid, status: .busy)
        let shown = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.button(ChatSendFixture.stopButton) != nil
        }
        guard shown, let stop = screen.button(ChatSendFixture.stopButton) else {
            verdict.require(false, "Stop shows again while busy", seen: "no Stop")
            setup.quitStub()
            return
        }
        let running = try await setup.stubPID() == pid
        verdict.require(running, "the stub still runs before Stop", seen: running ? "running" : "already ended")
        let help = stop.help ?? ""
        verdict.require(help.contains("Esc"), "Stop has a tooltip", seen: help.isEmpty ? "none" : help)
        try context.gate.press(stop)
        let ended = try await Waiter.until(timeout: Timing.chatSendWait) { try await setup.stubPID() == nil }
        verdict.require(ended, "Stop sends Esc: the stub process ends", seen: ended ? "exited" : "still running")
        try await showTerminal(context, screen)
        let printed = try await workspace.waitForText(timeout: Timing.chatSendWait) {
            $0.contains(AgentStubScript.exitLine)
        }
        verdict.require(printed, "the stub printed its exit line", seen: printed ? "shown" : "not in the terminal")
        if !ended {
            setup.quitStub()
        }
    }

    /// Closes the Chat (its control) so the terminal shows, as Show in Terminal would.
    @MainActor
    func showTerminal(_ context: CheckContext, _ screen: ChatSendScreen) async throws {
        guard let toggle = screen.toggle else { throw V1CheckError.notFound("the Chat control") }
        try context.gate.press(toggle)
        guard try await Waiter.until(timeout: Timing.chatSendWait, { screen.composer == nil }) else {
            throw V1CheckError.timedOut("the Chat closing")
        }
    }

    @MainActor
    func reopen(_ context: CheckContext, _ screen: ChatSendScreen) async throws {
        guard let toggle = screen.toggle else { throw V1CheckError.notFound("the Chat control") }
        try context.gate.press(toggle)
        guard try await Waiter.until(timeout: Timing.chatSendWait, { screen.composer != nil }) else {
            throw V1CheckError.timedOut("the Chat opening again")
        }
    }

    @MainActor
    private func resize(_ context: CheckContext, _ window: AXElement, to size: CGSize) throws {
        var wanted = size
        guard let value = AXValueCreate(.cgSize, &wanted) else { throw V1CheckError.tool("could not make an AXSize") }
        try context.gate.setAttribute(kAXSizeAttribute, to: value, on: window)
    }
}
