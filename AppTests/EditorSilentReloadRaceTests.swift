import CoreKit
import Foundation
@testable import Kite
import Testing

/// A silent reload (clean document, file changed on disk) never drops what the user typed while the disk copy was
/// loading: the load is held by the fake service until the test has typed.
@MainActor
struct EditorSilentReloadRaceTests {
    private let file = EditorFixture.file
    private let changed = FakeTextFileService.fingerprint(2)

    @Test func typingDuringASilentReloadKeepsTheTextAndShowsTheBanner() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        fixture.service.hold(file)
        let check = Task { await fixture.editor.handle(EditorFixture.folderEvent) }
        #expect(await Poll.until { fixture.service.loads.count == 2 }, "the silent reload is loading")

        hosted.type("mine ")
        fixture.service.releaseLoads()
        await check.value

        #expect(document.buffer.text == "mine let a = 1\n")
        #expect(fixture.editor.isDirty)
        #expect(document.buffer.undoManager.canUndo)
        #expect(fixture.editor.document?.pendingExternalChange == changed)
        #expect(fixture.editor.document?.fingerprint == FakeTextFileService.fingerprint(1))
    }

    @Test func theBannersReloadStillReplacesTheText() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        fixture.service.hold(file)
        let check = Task { await fixture.editor.handle(EditorFixture.folderEvent) }
        #expect(await Poll.until { fixture.service.loads.count == 2 })
        hosted.type("mine ")
        fixture.service.releaseLoads()
        await check.value

        await fixture.editor.reloadFromDisk()

        #expect(document.buffer.text == "theirs\n")
        #expect(!fixture.editor.isDirty)
        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(fixture.editor.document?.fingerprint == changed)
    }

    @Test func undoneTypingDuringASilentReloadStillAsks() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        fixture.service.hold(file)
        let check = Task { await fixture.editor.handle(EditorFixture.folderEvent) }
        #expect(await Poll.until { fixture.service.loads.count == 2 })
        hosted.type("x")
        document.buffer.undoManager.undo()
        #expect(!fixture.editor.isDirty)
        fixture.service.releaseLoads()
        await check.value

        #expect(document.buffer.text == "let a = 1\n")
        #expect(fixture.editor.document?.pendingExternalChange == changed)
    }
}
