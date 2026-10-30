import CoreKit
import Foundation
@testable import Kite
import Testing
import UniformTypeIdentifiers

/// The "Kind" row of the main area's Get Info block.
struct FileDetailKindTests {
    private let english = Locale(identifier: "en_US")

    private func detail(_ path: String, isDirectory: Bool = false) -> FileDetail {
        let info = FileInfo(
            url: URL(filePath: path, directoryHint: isDirectory ? .isDirectory : .notDirectory),
            isDirectory: isDirectory,
            size: 0,
            modificationDate: nil
        )
        return FileDetail(info: info, locale: english)
    }

    @Test func folderKindIsTheLocalizedFolderWord() throws {
        let kind = try #require(detail("/projects/a/Sources", isDirectory: true).kind)
        #expect(kind == String(localized: "detail.folder", table: "Workspace"))
        #expect(kind != "detail.folder")
    }

    @Test func fileKindIsTheSystemTypeDescription() throws {
        let kind = try #require(detail("/projects/a/notes.txt").kind)
        #expect(kind == UTType.plainText.localizedDescription)
    }

    @Test func fileWithoutExtensionHasNoKind() {
        #expect(detail("/projects/a/Makefile").kind == nil)
    }
}
