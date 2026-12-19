import Foundation
import LiveCheckCore

/// LF.chatsend's image step (CHATIMAGE): an invented PNG pasted into the composer through the copy's command channel,
/// which pastes it from a private pasteboard of the copy's own (the person's pasteboard is never touched). Its
/// thumbnail and remove button show by their VoiceOver labels; a message typed and sent with ↩ reaches the stub as one
/// bracketed paste holding the message and the image's temp file path, then one Return, and that file exists in the
/// copy's own temp folder while the session uses it.
extension ChatSendCheck {
    @MainActor
    func image(
        _ context: CheckContext, _ workspace: V1Workspace, _ screen: ChatSendScreen, _ verdict: inout TerminalVerdict
    ) async throws {
        let folder = ChatSendFixture.imageFolder(
            bundleID: context.identity.bundleID, temporaryDirectory: FileManager.default.temporaryDirectory
        )
        let before = Set(Self.images(in: folder))
        _ = try await Waiter.until(timeout: Timing.chatSendWait) { screen.composerIsFocused }
        try await context.gate.pasteImageThroughHook(ChatSendFixture.imagePNG)
        let shown = try await Waiter.until(timeout: Timing.chatSendWait) {
            screen.mentions(ChatSendFixture.pastedImageLabel) && screen.button(ChatSendFixture.removeImageButton) != nil
        }
        verdict.require(shown, "a pasted image shows as a thumbnail with its remove button", seen: screen.readout)
        _ = await context.screenshot()
        try await context.gate.type(ChatSendFixture.imageMessage)
        try await context.gate.send(KeyStroke(.returnKey))
        let gone = try await Waiter.until(timeout: Timing.chatSendWait) {
            !screen.mentions(ChatSendFixture.pastedImageLabel)
        }
        verdict.require(gone, "the thumbnail leaves with the message", seen: gone ? "gone" : "still shown")
        var written: [URL] = []
        _ = try await Waiter.until(timeout: Timing.chatSendWait) {
            written = Self.images(in: folder).filter { !before.contains($0) }
            return written.count == 1
        }
        verdict.require(
            written.count == 1,
            "one temp file is written in the copy's own temp folder",
            seen: "\(written.count) new in \(folder.path)"
        )
        guard let file = written.first else { return }
        try await expectSent(file, context, workspace, screen, &verdict)
    }

    /// The stub got the message and the image's path in one paste, and the image file is still there.
    @MainActor
    private func expectSent(
        _ file: URL, _ context: CheckContext, _ workspace: V1Workspace, _ screen: ChatSendScreen,
        _ verdict: inout TerminalVerdict
    ) async throws {
        try await showTerminal(context, screen)
        // The path as the copy built it, or with symlinks resolved (/var is /private/var).
        let expected = Set([file.path, file.resolvingSymlinksInPath().path].map {
            ChatSendFixture.imageMessage + "\n\n" + $0
        })
        let received = try await workspace.waitForText(timeout: Timing.chatSendWait) {
            StubPasteEcho.submittedPaste(in: $0).map(expected.contains) ?? false
        }
        let seen = StubPasteEcho.submittedPaste(in: workspace.terminalText) ?? "no submitted paste"
        verdict.require(
            received,
            "the stub reads the message and the image's path in one paste, then Return",
            seen: seen
        )
        let exists = FileManager.default.fileExists(atPath: file.path)
        verdict.require(exists, "the image file exists while the session uses it", seen: exists ? "exists" : "missing")
        try await reopen(context, screen)
    }

    /// The PNG files in the copy's image folder (none when it does not exist yet).
    private static func images(in folder: URL) -> [URL] {
        // `try?`: a folder not made yet has no files.
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "png" }.map(\.standardizedFileURL)
    }
}
