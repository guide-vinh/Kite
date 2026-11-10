import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// The save clean-ups (Settings > Editor > On save, step 44) on File > Save: off writes exactly the buffer; on trims
/// and adds the final break in the buffer (the editor shows it, Undo brings it back) and keeps the file's format; a
/// read-only document is never touched.
@MainActor
struct SaveCleanupSaveTests {
    private let file = EditorFixture.file

    private func open(_ fixture: EditorFixture, _ text: String, format: TextFileFormat, at url: URL? = nil) async {
        let url = url ?? file
        let snapshot = TextDocumentSnapshot(
            url: url, text: text, format: format, fingerprint: FakeTextFileService.fingerprint(1), readOnlyReason: nil
        )
        fixture.service.setLoad(.success(.text(snapshot)), for: url)
        await fixture.editor.open(url)
    }

    private static let crlfUTF16 = TextFileFormat(
        encoding: .utf16LittleEndian,
        hasByteOrderMark: true,
        lineEnding: .crlf
    )

    @Test func offWritesTheBufferUnchanged() async throws {
        let fixture = EditorFixture()
        await open(fixture, "a  \nb\t", format: Self.crlfUTF16)
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        #expect(await fixture.editor.save())
        let call = try #require(fixture.service.saves.last)
        #expect(Array(call.text.utf16) == Array("xa  \nb\t".utf16))
        #expect(call.format == Self.crlfUTF16)
    }

    @Test func onTrimsAndEndsWithABreakKeepingTheFormatAndUndo() async throws {
        let fixture = EditorFixture()
        fixture.appearance.editor.trimsTrailingWhitespaceOnSave = true
        fixture.appearance.editor.ensuresFinalNewlineOnSave = true
        await open(fixture, "a  \nb\t", format: Self.crlfUTF16)
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        #expect(await fixture.editor.save())
        let call = try #require(fixture.service.saves.last)
        #expect(Array(call.text.utf16) == Array("xa\nb\n".utf16), "the buffer's `\\n`; the service writes CRLF")
        #expect(call.format == Self.crlfUTF16, "encoding, BOM and line endings kept")
        let buffer = try #require(fixture.editor.document?.buffer)
        #expect(buffer.text == "xa\nb\n", "the editor shows what was written")
        #expect(!fixture.editor.isDirty)
        // The hosted test host never ends the run loop's event undo group between `type` and `save()` (measured:
        // `groupingLevel` stays 1), so here the typed "x" and the clean-up share one undo group; that they are two
        // steps when ⌘S is a later event is `SaveCleanupBufferTests::undoAfterTypingUndoesOnlyTheCleanup`.
        buffer.undoManager.undo()
        #expect(buffer.text == "a  \nb\t", "undo brings the whitespace back")
        #expect(fixture.editor.isDirty)
    }

    @Test func aMixedFileGetsItsFirstLineEnding() async throws {
        let fixture = EditorFixture()
        fixture.appearance.editor.ensuresFinalNewlineOnSave = true
        let mixed = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .mixed)
        await open(fixture, "a\r\nb\nc", format: mixed)
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        #expect(await fixture.editor.save())
        let call = try #require(fixture.service.saves.last)
        #expect(Array(call.text.utf16) == Array("xa\r\nb\nc\r\n".utf16))
    }

    @Test func aReadOnlyDocumentIsNeverCleanedUpOrSaved() async throws {
        let fixture = EditorFixture()
        fixture.appearance.editor.trimsTrailingWhitespaceOnSave = true
        fixture.appearance.editor.ensuresFinalNewlineOnSave = true
        fixture.service.setText(
            "a  ",
            at: file,
            fingerprint: FakeTextFileService.fingerprint(1),
            readOnlyReason: .notWritable
        )
        await fixture.editor.open(file)
        let document = try #require(fixture.editor.document)
        fixture.editor.cleanUpBeforeSaving(document)
        #expect(document.buffer.text == "a  ")
        #expect(document.buffer.changeCount == 0)
        #expect(await !(fixture.editor.save()))
        #expect(fixture.service.saves.isEmpty)
    }

    @Test func aMarkdownDocumentKeepsItsTrailingWhitespaceButGetsTheFinalBreak() async throws {
        let fixture = EditorFixture()
        fixture.appearance.editor.trimsTrailingWhitespaceOnSave = true
        fixture.appearance.editor.ensuresFinalNewlineOnSave = true
        let notes = EditorFixture.folder.appending(path: "notes.md", directoryHint: .notDirectory)
        let lf = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        await open(fixture, "first line  \nsecond\t", format: lf, at: notes)
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.type("x")
        #expect(await fixture.editor.save())
        let call = try #require(fixture.service.saves.last)
        #expect(call.text == "xfirst line  \nsecond\t\n", "the two spaces are a Markdown hard line break")
    }
}
