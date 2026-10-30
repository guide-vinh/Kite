import CoreKit
import Foundation
@testable import Kite
import Testing

/// The name sheet's model: live validation and the Rename preselection range.
struct FileNamePromptTests {
    private let folder = URL(filePath: "/project", directoryHint: .isDirectory)

    private func renamePrompt(_ name: String, isFolder: Bool = false) -> FileNamePrompt {
        FileNamePrompt(
            kind: .rename(item: folder.appending(path: name), isFolder: isFolder), folder: folder, text: name
        )
    }

    @Test func newPromptShowsNoMessageUntilEdited() {
        var prompt = FileNamePrompt(kind: .newFile, folder: folder)
        #expect(!prompt.isValid)
        #expect(prompt.validationMessage == nil)
        prompt.showsValidation = true
        #expect(prompt.validationMessage == FileSystemError.invalidName("").errorDescription)
    }

    @Test func validNameHasNoMessage() {
        var prompt = FileNamePrompt(kind: .newFolder, folder: folder, text: "Tài liệu")
        prompt.showsValidation = true
        #expect(prompt.isValid)
        #expect(prompt.validationMessage == nil)
    }

    @Test(arguments: [
        ("main.swift", "main"),
        ("archive.tar.gz", "archive.tar"),
        (".env", ".env"),
        ("Makefile", "Makefile"),
        ("báo cáo.md", "báo cáo"),
    ])
    func renamePreselectsTheNameWithoutItsExtension(name: String, selected: String) {
        let prompt = renamePrompt(name)
        #expect(String(prompt.text[prompt.baseNameRange]) == selected)
    }

    @Test func folderRenameSelectsTheWholeName() {
        let prompt = renamePrompt("v1.2", isFolder: true)
        #expect(String(prompt.text[prompt.baseNameRange]) == "v1.2")
    }
}
