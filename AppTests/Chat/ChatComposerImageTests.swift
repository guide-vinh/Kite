import CoreKit
import Foundation
@testable import Kite
import Testing

/// CHATIMAGE: images in the composer go with the next message: a pasted one is written by the store at the send and
/// its path typed after the text in the same paste; a dropped file goes by its own path; a failure brings the images
/// back with the draft; a refused image shows its error.
@MainActor
struct ChatComposerImageTests {
    private let dropped = URL(filePath: "/Users/sample/My Shots/gauge 1.png")

    private func openComposer() async throws -> (TerminalChatFixture, ChatComposerViewModel) {
        let fixture = await TerminalChatFixture()
        fixture.sessions[0].foregroundActivityResult = .running(processNames: ["claude"], includesClaude: true)
        _ = try #require(await fixture.openClaudeChat())
        return (fixture, try #require(fixture.chat.composer(forTab: fixture.claudeTab)))
    }

    private func pasted(_ byte: UInt8 = 1) -> ChatImageAttachment {
        ChatImageAttachment(source: .pasted(Data([byte]), .png), thumbnail: nil)
    }

    @Test func pastedAndDroppedImagesArePastedAfterTheText() async throws {
        let (fixture, composer) = try await openComposer()
        #expect(composer.take(.images([pasted(), ChatImageAttachment(source: .file(dropped), thumbnail: nil)])))
        composer.draft = "What is clipped?"
        let task = try #require(composer.send(activity: .idle, lastPromptID: nil))
        #expect(composer.attachments.isEmpty, "the images leave with the message")
        await task.value
        let text = "What is clipped?\n\n/private/tmp/kite\\ tests/Ảnh/image-1.png /Users/sample/My\\ Shots/gauge\\ 1.png"
        #expect(fixture.sessions[0].inputs == [.text(text), .key(.returnKey)])
        let saved = await fixture.images.saved
        #expect(saved.map(\.0) == [Data([1])] && saved.map(\.1) == [.png], "only the pasted one is written")
        fixture.chat.closeAll()
    }

    @Test func imagesAloneCanBeSent() async throws {
        let (fixture, composer) = try await openComposer()
        _ = composer.take(.images([ChatImageAttachment(source: .file(dropped), thumbnail: nil)]))
        #expect(composer.rules(for: .idle).canSend)
        await composer.send(activity: .idle, lastPromptID: nil)?.value
        #expect(fixture.sessions[0].inputs == [.text("/Users/sample/My\\ Shots/gauge\\ 1.png"), .key(.returnKey)])
        fixture.chat.closeAll()
    }

    @Test func aFailedSendBringsTheImagesBack() async throws {
        let (fixture, composer) = try await openComposer()
        fixture.sessions[0].foregroundActivityResult = .idle
        let image = pasted()
        _ = composer.take(.images([image]))
        await composer.send(activity: .idle, lastPromptID: nil)?.value
        #expect(composer.error == .claudeNotRunning)
        #expect(composer.attachments == [image])
        fixture.chat.closeAll()
    }

    @Test func anImageThatCannotBeSavedSendsNothing() async throws {
        let (fixture, composer) = try await openComposer()
        await fixture.images.setFailsSaving(true)
        _ = composer.take(.images([pasted()]))
        composer.draft = "look"
        await composer.send(activity: .idle, lastPromptID: nil)?.value
        #expect(fixture.sessions[0].inputs.isEmpty)
        #expect(composer.error == .imageNotSaved)
        #expect(composer.draft == "look" && composer.attachments.count == 1)
        fixture.chat.closeAll()
    }

    @Test func takeRemoveAndClose() async throws {
        let (fixture, composer) = try await openComposer()
        #expect(!composer.take(.notImages), "text is left to the text view")
        let first = pasted(1)
        let second = pasted(2)
        #expect(composer.take(.images([first, second])))
        composer.removeAttachment(id: first.id)
        #expect(composer.attachments == [second])
        #expect(composer.take(.rejected(.imageTooLarge(maxBytes: Limits.chatImageMaxBytes))))
        #expect(composer.error == .imageTooLarge(maxBytes: Limits.chatImageMaxBytes))
        #expect(composer.attachments == [second], "a refused image adds nothing")
        fixture.chat.close(fixture.claudeTab)
        #expect(composer.attachments.isEmpty, "the images go with the Chat")
    }
}
