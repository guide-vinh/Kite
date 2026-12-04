import Foundation
import LiveCheckCore
import Testing

/// LF.chatsend (CHATSEND): the stub's paste cue, reading its echo, and the invented Claude Code files.
struct ChatSendTests {
    private let layout = AgentStubLayout(root: URL(fileURLWithPath: "/tmp/kite-agent/stubs"))

    @Test func thePasteCueTurnsOnBracketedPasteAndMarksIt() {
        let text = AgentStubScript.text(kind: .claude, layout: layout, limitSeconds: 600)
        #expect(text.contains(
            "paste) echoing=1; pasting=1; printf '\\033[?2004h'; printf '%s\\n' '\(AgentStubScript.pasteModeLine)' ;;"
        ))
        #expect(text.contains("'[200~') inpaste=1; printf '\\n%s\\n' '\(AgentStubScript.pasteStartMark)'; continue ;;"))
        #expect(text.contains("'[201~') inpaste=; printf '\\n%s\\n' '\(AgentStubScript.pasteEndMark)'; continue ;;"))
        #expect(text.contains("if [ -z \"$pasting\" ]; then finish; fi"), "Escape still quits without the cue")
        #expect(text.contains("*) finish ;;"), "a lone Escape (Stop) ends the stub")
        #expect(AgentStubCue.paste.fileText(sequence: 3) == "3 paste\n")
    }

    @Test func theEchoReadsAsOnePasteThenReturn() {
        let terminal = """
        ✻ Claude Code (Kite live-check stub, not the real tool)

        \(AgentStubScript.pasteStartMark)
        Hello from the Chat
        \(AgentStubScript.pasteLineBreakMark)
        second line
        \(AgentStubScript.pasteEndMark)

        \(AgentStubScript.returnMark)
        """
        let events = StubPasteEcho.events(in: terminal)
        #expect(events == StubPasteEcho.expected(lines: [ChatSendFixture.firstLine, ChatSendFixture.secondLine]))
        #expect(events == [.pasteStart, .text("Hello from the Chat"), .lineBreak, .text("second line"), .pasteEnd,
                           .returnKey])
    }

    @Test func typedKeysOrAReturnInsideThePasteDoNotMatch() {
        let typed = "Hello from the Chat\n\(AgentStubScript.returnMark)"
        #expect(StubPasteEcho.events(in: typed).isEmpty, "no paste start: typed, not pasted")
        let early = """
        \(AgentStubScript.pasteStartMark)
        Hello from the Chat
        \(AgentStubScript.returnMark)
        """
        #expect(StubPasteEcho.events(in: early) != StubPasteEcho.expected(lines: [ChatSendFixture.firstLine]))
    }

    @Test func thePidRecordCarriesWhatKiteReads() throws {
        let started = Date(timeIntervalSince1970: 1_700_000_000.25)
        let data = try ChatSendFixture.pidRecord(pid: 4242, startedAt: started, cwd: "/work/p1", status: .busy)
        let record = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(record["sessionId"] as? String == ChatSendFixture.sessionID)
        #expect(record["cwd"] as? String == "/work/p1")
        #expect(record["startedAt"] as? Int64 == 1_700_000_000_250)
        #expect(record["status"] as? String == "busy")
        let waiting = try ChatSendFixture.pidRecord(
            pid: 4242, startedAt: started, cwd: "/work/p1", status: .waitingForPermission
        )
        let waitingRecord = try #require(try JSONSerialization.jsonObject(with: waiting) as? [String: Any])
        #expect(waitingRecord["status"] as? String == "waiting")
        #expect(waitingRecord["waitingFor"] as? String == "permission prompt")
        #expect(ChatSendFixture.pidPath(4242) == "sessions/4242.json")
    }

    @Test func theTranscriptGainsTheSentPrompt() throws {
        let before = try lines(ChatSendFixture.transcript(sent: false))
        let after = try lines(ChatSendFixture.transcript(sent: true))
        #expect(before.count == 2 && after.count == 3)
        let message = try #require(after.last?["message"] as? [String: Any])
        #expect(message["content"] as? String == ChatSendFixture.message)
        #expect(after.last?["type"] as? String == "user")
        #expect(ChatSendFixture.transcriptPath().hasSuffix("/\(ChatSendFixture.sessionID).jsonl"))
        #expect(!ChatSendFixture.configFolder.lowercased().contains("claude"), "no path component names an agent")
    }

    @Test func theFolderPreferenceIsStoredAsKiteStoresSettings() throws {
        let data = try ChatSendFixture.configOverrideValue(path: "/agent/chat-send/config")
        #expect(try JSONDecoder().decode(String.self, from: data) == "/agent/chat-send/config")
    }

    /// CHATIMAGE: the last paste's text (line breaks as `\n`, the terminal's wraps joined) once a Return followed it.
    @Test func theSubmittedPasteJoinsWrappedLines() {
        let terminal = """
        \(AgentStubScript.pasteStartMark)
        Describe this image
        \(AgentStubScript.pasteLineBreakMark)
        \(AgentStubScript.pasteLineBreakMark)
        /var/folders/ab/cd/T/com.example/Chat
        Images/1.png
        \(AgentStubScript.pasteEndMark)
        \(AgentStubScript.returnMark)
        """
        let path = "/var/folders/ab/cd/T/com.example/ChatImages/1.png"
        #expect(StubPasteEcho.submittedPaste(in: terminal) == "Describe this image\n\n" + path)
        let unsent = terminal.replacingOccurrences(of: AgentStubScript.returnMark, with: "")
        #expect(StubPasteEcho.submittedPaste(in: unsent) == nil, "no Return after the paste")
    }

    @Test func theImagePasteCommandCarriesThePNG() {
        #expect(ChatSendFixture.imagePNG.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        let info = CopyHook.pasteImageCommand(png: ChatSendFixture.imagePNG, id: "x", pid: 9)
        #expect(info[CopyHook.Field.kind] as? String == "pasteImage")
        let decoded = (info[CopyHook.Field.characters] as? String).flatMap { Data(base64Encoded: $0) }
        #expect(decoded == ChatSendFixture.imagePNG)
    }

    private func lines(_ data: Data) throws -> [[String: Any]] {
        try String(decoding: data, as: UTF8.self).split(separator: "\n").map { line in
            try #require(try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
        }
    }
}
