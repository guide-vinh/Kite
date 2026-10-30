import CoreKit
import Foundation
@testable import Kite
import Testing

/// Saving never overwrites a disk copy another program changed (FR-EDIT-08): while the "changed on disk" banner is
/// shown nothing is written, a save the service refuses shows the banner, and only Keep Mine lets the next save write.
@MainActor
struct EditorSaveConflictTests {
    private let file = EditorFixture.file
    private let loaded = FakeTextFileService.fingerprint(1)
    private let changed = FakeTextFileService.fingerprint(2)

    @Test func saveWhileTheBannerIsShownWritesNothing() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        await fixture.editor.handle(EditorFixture.folderEvent)
        #expect(fixture.editor.document?.pendingExternalChange == changed)

        #expect(!fixture.editor.canSave)
        #expect(await fixture.editor.save() == false)

        #expect(fixture.service.saves.isEmpty)
        #expect(document.buffer.text == "mine let a = 1\n")
        #expect(fixture.editor.isDirty)
        #expect(fixture.errors.message == nil, "the banner asks; no generic error")
    }

    @Test func saveRefusedByTheServiceShowsTheBanner() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setFingerprint(.success(changed), for: file)
        fixture.service.setSaveResult(.failure(.changedOnDisk(path: file.path(percentEncoded: false))))

        #expect(await fixture.editor.save() == false)

        #expect(fixture.service.saves.map(\.expected) == [loaded], "the loaded copy is the expected one")
        #expect(fixture.editor.document?.pendingExternalChange == changed)
        #expect(fixture.editor.document?.fingerprint == loaded)
        #expect(document.buffer.text == "mine let a = 1\n")
        #expect(fixture.editor.isDirty)
        #expect(!fixture.editor.canSave)
        #expect(fixture.errors.message == nil, "the banner asks; no generic error")
    }

    @Test func keepMineAfterARefusedSaveLetsTheNextSaveWrite() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setFingerprint(.success(changed), for: file)
        fixture.service.setSaveResult(.failure(.changedOnDisk(path: file.path(percentEncoded: false))))
        #expect(await fixture.editor.save() == false)

        fixture.editor.keepMine()
        let saved = FakeTextFileService.fingerprint(3)
        fixture.service.setSaveResult(.success(saved))

        #expect(fixture.editor.canSave)
        #expect(await fixture.editor.save())
        #expect(fixture.service.saves.last?.expected == changed, "Keep Mine adopted the disk copy")
        #expect(fixture.service.saves.last?.text == "mine let a = 1\n")
        #expect(!fixture.editor.isDirty)
        #expect(fixture.editor.document?.fingerprint == saved)
    }

    @Test func refusedSaveOfADeletedFileShowsTheDeletedNotice() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setFingerprint(.success(nil), for: file)
        fixture.service.setSaveResult(.failure(.changedOnDisk(path: file.path(percentEncoded: false))))

        #expect(await fixture.editor.save() == false)

        #expect(fixture.editor.document?.isDeletedOnDisk == true)
        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(fixture.editor.isDirty)
    }
}
