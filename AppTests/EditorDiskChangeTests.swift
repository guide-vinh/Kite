import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Changes made on disk by other programs while a file is open (fake service; the watcher's events are built here).
@MainActor
struct EditorDiskChangeTests {
    private let file = EditorFixture.file
    private let changed = FakeTextFileService.fingerprint(2)

    @Test func eventForAnotherFolderIsIgnored() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let elsewhere = URL(filePath: "/project/docs/", directoryHint: .isDirectory)
        await fixture.editor.handle(FileChangeEvent(
            directories: [elsewhere],
            gitMetadataChanged: true,
            requiresRescan: false
        ))
        #expect(fixture.service.fingerprintChecks.isEmpty)
    }

    @Test func eventForTheFolderWithATrailingSlashChecksTheFile() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let slashed = URL(filePath: "/project/src/", directoryHint: .isDirectory)
        await fixture.editor.handle(FileChangeEvent(
            directories: [slashed],
            gitMetadataChanged: false,
            requiresRescan: false
        ))
        #expect(fixture.service.fingerprintChecks == [file])
    }

    @Test func rescanChecksTheFile() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        await fixture.editor.handle(FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true))
        #expect(fixture.service.fingerprintChecks == [file])
    }

    @Test func ownSaveEventShowsNoBannerAndDoesNotReload() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        fixture.service.setSaveResult(.success(changed))
        #expect(await fixture.editor.save())

        await fixture.editor.handle(EditorFixture.folderEvent)

        #expect(fixture.service.fingerprintChecks == [file])
        #expect(fixture.service.loads.count == 1)
        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(fixture.editor.document?.buffer.text == "xlet a = 1\n")
    }

    @Test func externalChangeWhileCleanReloadsSilentlyKeepingTheSelection() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile("0123456789\nabcdef\n")
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.textView.setSelectedRange(NSRange(location: 8, length: 6))
        fixture.service.setText("short\nfile\n", at: file, fingerprint: changed)

        await fixture.editor.handle(EditorFixture.folderEvent)

        #expect(fixture.editor.document?.buffer === document.buffer)
        #expect(document.buffer.text == "short\nfile\n")
        #expect(hosted.textView.selectedRange() == NSRange(location: 8, length: 3))
        #expect(!fixture.editor.isDirty)
        #expect(fixture.editor.document?.fingerprint == changed)
        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(!document.buffer.undoManager.canUndo)
    }

    @Test func externalChangeWhileDirtyShowsTheBannerAndKeepsTheText() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)

        await fixture.editor.handle(EditorFixture.folderEvent)

        #expect(fixture.editor.document?.pendingExternalChange == changed)
        #expect(document.buffer.text == "mine let a = 1\n")
        #expect(fixture.editor.isDirty)
        #expect(fixture.service.loads.count == 1)
    }

    @Test func reloadTakesTheDiskCopyAndHidesTheBanner() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        await fixture.editor.handle(EditorFixture.folderEvent)

        await fixture.editor.reloadFromDisk()

        #expect(document.buffer.text == "theirs\n")
        #expect(!fixture.editor.isDirty)
        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(fixture.editor.document?.fingerprint == changed)
    }

    @Test func keepMineHidesTheBannerAndTheNextSaveOverwrites() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("mine ")
        fixture.service.setText("theirs\n", at: file, fingerprint: changed)
        await fixture.editor.handle(EditorFixture.folderEvent)

        fixture.editor.keepMine()

        #expect(fixture.editor.document?.pendingExternalChange == nil)
        #expect(fixture.editor.document?.fingerprint == changed)
        #expect(document.buffer.text == "mine let a = 1\n")
        await fixture.editor.handle(EditorFixture.folderEvent)
        #expect(fixture.editor.document?.pendingExternalChange == nil, "the same change does not ask again")
        #expect(await fixture.editor.save())
        #expect(fixture.service.saves.last?.text == "mine let a = 1\n")
    }

    /// AUDITBASIC 4: a deleted open file said "Save is unavailable"; Save now writes it again as a new file.
    @Test func deletedOnDiskKeepsTheTextAndSaveRecreatesTheFile() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        fixture.service.setFingerprint(.success(nil), for: file)

        await fixture.editor.handle(EditorFixture.folderEvent)

        #expect(fixture.editor.document?.isDeletedOnDisk == true)
        #expect(fixture.editor.document?.headerNotice == .deletedOnDisk)
        #expect(document.buffer.text == "xlet a = 1\n")
        #expect(fixture.editor.canSave)
        #expect(await fixture.editor.save())
        #expect(fixture.service.saves.isEmpty, "never an overwrite")
        #expect(fixture.service.creates.map(\.text) == ["xlet a = 1\n"])
        #expect(fixture.service.creates.first?.url == file)
        #expect(fixture.editor.document?.isDeletedOnDisk == false)
        #expect(fixture.editor.document?.headerNotice == nil)
        #expect(fixture.editor.document?.fingerprint == FakeTextFileService.fingerprint(2))
        #expect(!document.buffer.isDirty)
        #expect(fixture.errors.message == nil)
    }

    @Test func saveRecreatesADeletedFileEvenWithoutChanges() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        fixture.service.setFingerprint(.success(nil), for: file)
        await fixture.editor.handle(EditorFixture.folderEvent)
        #expect(fixture.editor.canSave)
        #expect(await fixture.editor.save())
        #expect(fixture.service.creates.map(\.text) == ["let a = 1\n"])
        #expect(!fixture.editor.canSave)
    }

    /// Another program put a file at the path before Save: nothing is written, and the disk check after the save
    /// shows the file is back (the "changed on disk" banner, as the typed text is kept).
    @Test func recreateRefusedWhenAFileIsBackShowsTheChangedBanner() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        fixture.service.setFingerprint(.success(nil), for: file)
        await fixture.editor.handle(EditorFixture.folderEvent)
        fixture.service.setCreateResult(.failure(.changedOnDisk(path: file.path(percentEncoded: false))))
        fixture.service.setFingerprint(.success(changed), for: file)

        #expect(await fixture.editor.save() == false)

        #expect(fixture.editor.document?.isDeletedOnDisk == false)
        #expect(fixture.editor.document?.pendingExternalChange == changed)
        #expect(document.buffer.text == "xlet a = 1\n")
        #expect(fixture.errors.message == nil)
    }

    @Test func recreateFailureGoesToTheBanner() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        fixture.service.setFingerprint(.success(nil), for: file)
        await fixture.editor.handle(EditorFixture.folderEvent)
        let denied = TextFileError.permissionDenied(path: file.path(percentEncoded: false))
        fixture.service.setCreateResult(.failure(denied))
        #expect(await fixture.editor.save() == false)
        #expect(fixture.editor.document?.isDeletedOnDisk == true)
        #expect(fixture.errors.message == denied.errorDescription)
    }

    @Test func fileRecreatedAfterDeletionClearsTheNotice() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        fixture.service.setFingerprint(.success(nil), for: file)
        await fixture.editor.handle(EditorFixture.folderEvent)
        #expect(fixture.editor.document?.isDeletedOnDisk == true)
        fixture.service.setText("back\n", at: file, fingerprint: changed)

        await fixture.editor.handle(EditorFixture.folderEvent)

        #expect(fixture.editor.document?.isDeletedOnDisk == false)
        #expect(fixture.editor.document?.buffer.text == "back\n")
    }

    @Test func fingerprintErrorGoesToTheBanner() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        fixture.service.setFingerprint(.failure(.permissionDenied(path: "/project/src/main.swift")), for: file)
        await fixture.editor.checkDisk()
        #expect(fixture.errors.message != nil)
    }

    @Test func becomingActiveChecksTheOpenFile() async {
        let workspaceFixture = WorkspaceFixture()
        let root = URL(filePath: "/project", directoryHint: .isDirectory)
        let workspace = workspaceFixture.makeWorkspace(project: root)
        workspaceFixture.textFiles.setText("a", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.select(file).value
        workspaceFixture.textFiles.setText("b", at: file, fingerprint: changed)

        await workspace.applicationDidBecomeActive().value

        #expect(workspaceFixture.textFiles.fingerprintChecks == [file])
        #expect(workspace.editorTabs.activeEditor?.document?.buffer.text == "b")
    }
}
