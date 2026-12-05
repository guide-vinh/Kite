import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Opening files in the editor and saving them, over a fake text file service.
@MainActor
struct EditorViewModelTests {
    private let file = EditorFixture.file

    @Test func textFileOpensWithItsLanguageFormatAndFingerprint() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile("import Foundation\n")
        #expect(document.buffer.text == "import Foundation\n")
        #expect(document.language == .swift)
        #expect(document.format == TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf))
        #expect(document.fingerprint == FakeTextFileService.fingerprint(1))
        #expect(!document.isReadOnly)
        #expect(fixture.editor.notice == nil)
        #expect(!fixture.editor.isDirty)
        #expect(!fixture.editor.canSave)
    }

    @Test func shebangPicksTheLanguageOfAFileWithoutExtension() async {
        let fixture = EditorFixture()
        let script = EditorFixture.folder.appending(path: "build", directoryHint: .notDirectory)
        fixture.service.setText(
            "#!/usr/bin/env python3\nprint(1)\n",
            at: script,
            fingerprint: FakeTextFileService.fingerprint(1)
        )
        await fixture.editor.open(script)
        #expect(fixture.editor.document?.language == .python)
    }

    @Test func binaryShowsTheNoticeAndGetInfo() async {
        let fixture = EditorFixture()
        fixture.service.setLoad(.success(.binary(size: 42)), for: file)
        let showsInfo = await fixture.editor.open(file)
        #expect(showsInfo)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == .binary)
        #expect(fixture.errors.message == nil)
    }

    @Test func tooLargeShowsTheNoticeWithTheLoadLimit() async {
        let fixture = EditorFixture()
        fixture.service.setLoad(.success(.tooLarge(size: Limits.maxLoadableFileSize + 1)), for: file)
        let showsInfo = await fixture.editor.open(file)
        #expect(showsInfo)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == .tooLarge(limit: Limits.maxLoadableFileSize))
        #expect(fixture.editor.notice?.replacesEditor == true)
    }

    @Test func notWritableOpensReadOnlyWithANotice() async throws {
        let fixture = EditorFixture()
        fixture.service.setText(
            "x",
            at: file,
            fingerprint: FakeTextFileService.fingerprint(1),
            readOnlyReason: .notWritable
        )
        await fixture.editor.open(file)
        let document = try #require(fixture.editor.document)
        #expect(document.isReadOnly)
        #expect(document.headerNotice == .readOnlyNotWritable)
        #expect(document.highlightsSyntax)
        let configuration = fixture.editor.configuration(
            for: document,
            palette: EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        )
        #expect(!configuration.isEditable)
        #expect(!fixture.editor.canSave)
    }

    @Test func tooLargeToEditOpensReadOnlyWithoutHighlighting() async throws {
        let fixture = EditorFixture()
        fixture.service.setText(
            "x",
            at: file,
            fingerprint: FakeTextFileService.fingerprint(1),
            readOnlyReason: .tooLargeToEdit
        )
        await fixture.editor.open(file)
        let document = try #require(fixture.editor.document)
        #expect(document.headerNotice == .readOnlyTooLarge(limit: Limits.maxEditableFileSize))
        let configuration = fixture.editor.configuration(
            for: document,
            palette: EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .dark)
        )
        #expect(!configuration.isEditable)
        #expect(!configuration.highlightsSyntax)
    }

    @Test func configurationComesFromSettings() async throws {
        let fixture = EditorFixture()
        // Soft wrap by default lives in the shared editor options (live in every window, step 44), like the font.
        fixture.appearance.editor.wrapsLinesByDefault = true
        fixture.appearance.editor.tabWidth = 2 // AUDIT3 ST16: the shared editor options, live in every window.
        // The font comes from the shared appearance settings (live), not from the store.
        fixture.appearance.terminalFontName = "Menlo"
        fixture.appearance.editorFontSize = 15
        let document = try await fixture.openFile()
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        let configuration = fixture.editor.configuration(for: document, palette: palette)
        #expect(configuration.wrapsLines)
        #expect(configuration.tabWidth == 2)
        #expect(configuration.fontName == "Menlo")
        #expect(configuration.fontSize == 15)
        #expect(configuration.isEditable)
        #expect(configuration.highlightsSyntax)
        #expect(configuration.language == .swift)
        #expect(configuration.palette == palette)
    }

    @Test func editorSettingsDefaults() {
        let store = FakeSettingsStore()
        #expect(store.value(for: AppSettings.editorWrapsLines) == false)
        #expect(store.value(for: AppSettings.editorTabWidth) == 4)
        #expect(Limits.maxEditableFileSize == 2 * 1024 * 1024)
        #expect(Limits.maxLoadableFileSize == 20 * 1024 * 1024)
        #expect(Limits.textFiles == TextFileLimits(maxEditableSize: 2_097_152, maxLoadableSize: 20_971_520))
    }

    @Test func staleLoadNeverReplacesANewerSelection() async {
        let fixture = EditorFixture()
        fixture.service.setText("old", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.service.setText("new", at: EditorFixture.other, fingerprint: FakeTextFileService.fingerprint(2))
        fixture.service.hold(file)
        let slow = Task { await fixture.editor.open(file) }
        #expect(await Poll.until { fixture.service.loads.contains(file) })
        await fixture.editor.open(EditorFixture.other)
        fixture.service.releaseLoads()
        let showsInfo = await slow.value
        #expect(!showsInfo)
        #expect(fixture.editor.document?.url == EditorFixture.other)
        #expect(fixture.editor.document?.buffer.text == "new")
    }

    @Test func loadErrorGoesToTheBanner() async throws {
        let fixture = EditorFixture()
        fixture.service.setLoad(.failure(.unreadable(path: "/project/src/main.swift")), for: file)
        let showsInfo = await fixture.editor.open(file)
        #expect(!showsInfo)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == nil)
        let message = try #require(fixture.errors.message)
        #expect(message == TextFileError.unreadable(path: "/project/src/main.swift").errorDescription)
    }

    @Test func missingFileShowsTheNotFoundNoticeNotTheBanner() async {
        let fixture = EditorFixture()
        fixture.service.setLoad(.failure(.notFound(path: "/project/src/main.swift")), for: file)
        let showsInfo = await fixture.editor.open(file)
        #expect(!showsInfo)
        #expect(fixture.editor.notice == .notFound)
        #expect(fixture.errors.message == nil)
    }

    @Test func folderShowsGetInfoWithoutNoticeOrBanner() async {
        let fixture = EditorFixture()
        fixture.service.setLoad(.failure(.isDirectory(path: "/project/src")), for: EditorFixture.folder)
        let showsInfo = await fixture.editor.open(EditorFixture.folder)
        #expect(showsInfo)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == nil)
        #expect(fixture.errors.message == nil)
    }

    @Test func reselectingTheOpenFileKeepsItsBuffer() async throws {
        let fixture = EditorFixture()
        let document = try await fixture.openFile()
        await fixture.editor.open(URL(filePath: "/project/src/./main.swift"))
        #expect(fixture.editor.document?.buffer === document.buffer)
        #expect(fixture.service.loads.count == 1)
    }

    @Test func saveWritesTheBufferInTheSnapshotFormatAndMarksClean() async throws {
        let fixture = EditorFixture()
        let crlf = FakeTextFileService.snapshot("a\nb\n", at: file, lineEnding: .crlf)
        fixture.service.setLoad(.success(.text(crlf)), for: file)
        await fixture.editor.open(file)
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        #expect(fixture.editor.isDirty)
        #expect(fixture.editor.canSave)
        fixture.service.setSaveResult(.success(FakeTextFileService.fingerprint(9)))

        #expect(await fixture.editor.save())

        let call = try #require(fixture.service.saves.last)
        #expect(call.text == "xa\nb\n")
        #expect(call.url == file)
        #expect(call.format == crlf.format)
        #expect(!fixture.editor.isDirty)
        #expect(fixture.editor.document?.fingerprint == FakeTextFileService.fingerprint(9))
    }

    @Test func saveErrorGoesToTheBannerAndStaysDirty() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        fixture.service.setSaveResult(.failure(.permissionDenied(path: "/project/src/main.swift")))

        #expect(await fixture.editor.save() == false)

        #expect(fixture.editor.isDirty)
        #expect(fixture.errors.message == TextFileError.permissionDenied(path: "/project/src/main.swift")
            .errorDescription)
        #expect(fixture.editor.document?.fingerprint == FakeTextFileService.fingerprint(1))
    }

    @Test func cleanDocumentIsNotSaved() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        #expect(await fixture.editor.save() == false)
        #expect(fixture.service.saves.isEmpty)
    }

    @Test func closingTheSelectionClearsTheEditor() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        await fixture.editor.open(nil)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == nil)
    }
}
