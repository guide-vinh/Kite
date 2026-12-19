import CoreGraphics
import Foundation
import LiveCheckCore

/// IW.chatdrop (CHATIMAGE, classic mode, the idle window's pointer part): an invented PNG in p1's file tree dragged
/// with the real pointer onto the Chat composer (LF.chatsend's setup: the claude stub in p1, its Chat open). The
/// composer shows the file as a thumbnail labelled with its name and a remove button; a typed message sent with ↩
/// reaches the stub as one bracketed paste holding the message, a blank line and the file's own path (a dropped file
/// is sent by its path, no temp copy; read with the terminal maximized). The drag runs only while the Mac is idle and
/// the copy's window is under both ends (`PointerDragPolicy`); background mode: NOT RUN "needs idle" at the drag.
struct IdleChatDropCheck: Check {
    let id = "IW.chatdrop"
    static let imageName = "iw-drop.png"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let setup = ChatSendSetup(context: context, workspace: workspace)
        let image = context.fixture("projects/\(ChatSendFixture.project)/\(Self.imageName)").standardizedFileURL
        guard context.paths.isInsideAgentFolder(image) else {
            throw HarnessError.safetyRefusal("fixture image \(image.path) is outside the agent folder")
        }
        do {
            try ChatSendFixture.imagePNG.write(to: image, options: .atomic)
            try await setup.prepare()
            let outcome = try await drive(context, workspace, setup)
            await finish(context, workspace, setup, image)
            return outcome
        } catch {
            setup.quitStub()
            await finish(context, workspace, setup, image)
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
        defer { setup.quitStub() }
        guard try await ChatSendCheck().open(context, screen, &verdict) else { return verdict.outcome }
        let row = try await EditorDriver(context: context).waitForRow(
            named: Self.imageName, in: ChatSendFixture.project
        )
        guard let rowFrame = EditorAX.frame(row), let target = screen.composer.flatMap(TerminalAX.frame(of:)) else {
            verdict.require(false, "the tree row of \(Self.imageName) and the composer on screen", seen: screen.readout)
            return verdict.outcome
        }
        let start = CGPoint(x: rowFrame.midX, y: rowFrame.midY)
        let end = CGPoint(x: target.midX, y: target.midY)
        let gate = context.gate
        if let refusal = gate.pointerDragRefusal(from: start, to: end, minimumIdle: Timing.dtPointerMinimumIdle) {
            return .notRun("pointer drag not allowed: \(refusal)")
        }
        try await gate.pointerDrag(from: start, to: end, steps: Limits.pointerDragSteps)
        let shown = try await Waiter.until(timeout: Timing.chatSendWait) {
            thumbnailShown(screen)
        }
        verdict.require(
            shown,
            "the dropped file shows as a thumbnail named \(Self.imageName) with its remove button",
            seen: shown ? "shown" : screen.readout
        )
        context.resultScreenshot = await context.screenshot()
        guard shown else { return verdict.outcome }
        try await send(context, workspace, screen, &verdict)
        return verdict.outcome
    }

    /// The message typed and sent with ↩: the thumbnail leaves, the stub reads the message and the file's path.
    @MainActor
    private func send(
        _ context: CheckContext, _ workspace: V1Workspace, _ screen: ChatSendScreen, _ verdict: inout TerminalVerdict
    ) async throws {
        if !screen.composerIsFocused, let composer = screen.composer.flatMap(TerminalAX.frame(of:)) {
            try await context.gate.click(at: CGPoint(x: composer.midX, y: composer.midY))
        }
        _ = try await Waiter.until(timeout: Timing.chatSendWait) { screen.composerIsFocused }
        try await context.gate.type(ChatSendFixture.imageMessage)
        try await context.gate.send(KeyStroke(.returnKey))
        let gone = try await Waiter.until(timeout: Timing.chatSendWait) { !thumbnailShown(screen) }
        verdict.require(gone, "the thumbnail leaves with the message", seen: gone ? "gone" : "still shown")
        try await ChatSendCheck().showTerminal(context, screen)
        try await maximizeTerminal(context, workspace)
        let received = try await workspace.waitForText(timeout: Timing.chatSendWait) {
            StubPasteEcho.submittedPaste(in: $0).map(Self.isDropPaste) ?? false
        }
        let text = workspace.terminalText
        let seen = StubPasteEcho.submittedPaste(in: text) ?? "no submitted paste"
        if !received {
            // The stub's last lines (fixture text only): what it read instead (hosted run 47393772781).
            let tail = text.components(separatedBy: .newlines).filter { !$0.isEmpty }.suffix(Self.loggedLines)
            context.log("terminal's last lines: \(tail.joined(separator: " ⏎ "))")
        }
        verdict.require(
            received,
            "the stub reads the message and the dropped file's own path in one paste",
            seen: seen
        )
    }

    /// The terminal's Accessibility value holds its drawn rows only. On a 1024 pt screen (the hosted runner) the
    /// panel shows about 16 rows, fewer than the stub's echo of the paste took while the Chat made the terminal
    /// narrow, so its start scrolled out of view (hosted run 47393772781). Maximize Terminal shows them all.
    @MainActor
    private func maximizeTerminal(_ context: CheckContext, _ workspace: V1Workspace) async throws {
        guard let window = workspace.frontWindow,
              let button = TerminalAX.button(TerminalLabels.maximizeButton, under: window)
        else {
            context.log("no \(TerminalLabels.maximizeButton) button; reading the terminal as it is")
            return
        }
        try context.gate.press(button)
        try await Waiter.pause(Timing.stripSettle)
    }

    /// How many of the terminal's last lines a failed send logs.
    private static let loggedLines = 16

    /// The message, a blank line, then a path ending in the fixture file's name.
    private static func isDropPaste(_ paste: String) -> Bool {
        paste.hasPrefix(ChatSendFixture.imageMessage + "\n\n") && paste.hasSuffix("/" + imageName)
    }

    /// The composer shows the dropped file: its remove button and the thumbnail's VoiceOver label, which names the
    /// file. Its AX role is SwiftUI's, so it is found by its label, as LF.chatsend does (hosted run 47390477201: the
    /// label is "Image iw-drop.png", never the bare name, which only the tree row shows).
    @MainActor
    private func thumbnailShown(_ screen: ChatSendScreen) -> Bool {
        screen.button(ChatSendFixture.removeImageButton) != nil && screen.mentions(Self.thumbnailLabel)
    }

    /// Chat chat.composer.image.file ("Image \(fileName)"), the copy runs in English.
    private static let thumbnailLabel = "Image \(imageName)"

    private func finish(
        _ context: CheckContext, _ workspace: V1Workspace, _ setup: ChatSendSetup, _ image: URL
    ) async {
        await workspace.endSession(stopping: [])
        await setup.cleanUp()
        do {
            if FileManager.default.fileExists(atPath: image.path) {
                try FileManager.default.removeItem(at: image)
            }
        } catch {
            context.log("cleanup \(image.lastPathComponent): \(error.localizedDescription)")
        }
    }
}
