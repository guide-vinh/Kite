import CoreKit
import Foundation
@testable import Kite

/// An `EditorViewModel` over a fake text file service, with its error slot and settings.
@MainActor
struct EditorFixture {
    static let folder = URL(filePath: "/project/src", directoryHint: .isDirectory)
    static let file = folder.appending(path: "main.swift", directoryHint: .notDirectory)
    static let other = folder.appending(path: "other.swift", directoryHint: .notDirectory)
    /// A folder event as the watcher sends it (directory URLs end with `/`).
    static let folderEvent = FileChangeEvent(directories: [folder], gitMetadataChanged: false, requiresRescan: false)

    let service = FakeTextFileService()
    let images = FakeImageFileLoader()
    let errors = WorkspaceErrorReporter()
    let store = FakeSettingsStore()
    let editor: EditorViewModel
    /// The shared code font settings the editor reads its font from (over `store`).
    let appearance: AppearanceSettingsViewModel

    init(appearance: AppearanceSettingsViewModel? = nil) {
        let appearance = appearance
            ?? AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        self.appearance = appearance
        editor = EditorViewModel(
            service: service, images: images, settings: store, appearance: appearance, errors: errors,
            logger: WorkspaceFixture.logger
        )
    }

    /// Opens `file` holding `text` (fingerprint size 1) and returns its document.
    func openFile(_ text: String = "let a = 1\n") async throws -> EditorDocument {
        service.setText(text, at: Self.file, fingerprint: FakeTextFileService.fingerprint(1))
        await editor.open(Self.file)
        guard let document = editor.document else {
            throw FixtureError.notOpened
        }
        return document
    }

    enum FixtureError: Error {
        case notOpened
        case noTextView
    }

    /// Hosts the open document's editor so tests can type into it.
    func hostedEditor() throws -> HostedEditor {
        guard let document = editor.document, let hosted = HostedEditor(document: document, editor: editor) else {
            throw FixtureError.noTextView
        }
        return hosted
    }
}
