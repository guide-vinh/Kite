import CoreKit
import EditorKit
import Foundation
@testable import Kite
import os

/// A Markdown document open in an `EditorViewModel` over fakes, and a preview of it whose debounce waits for
/// `sleeper` and whose parses are recorded (text and whether they ran on the main thread).
@MainActor
struct MarkdownPreviewFixture {
    struct ParseCall: Equatable {
        let text: String
        let onMainThread: Bool
    }

    static let project = URL(filePath: "/work/kite-notes", directoryHint: .isDirectory)
    static let document = project.appending(path: "docs/README.md", directoryHint: .notDirectory)

    let editorFixture = EditorFixture()
    let sleeper = FakeSleeper()
    let images = FakeImageFileLoader()
    let externalURLs = FakeExternalURLOpener()
    let parses = OSAllocatedUnfairLock<[ParseCall]>(initialState: [])
    let openedFiles = CallRecorder<URL>()

    var editor: EditorViewModel {
        editorFixture.editor
    }

    /// Opens `text` as the document (the preview is made separately, `makePreview()`).
    func open(_ text: String, at url: URL = Self.document) async throws -> EditorDocument {
        editorFixture.service.setText(text, at: url, fingerprint: FakeTextFileService.fingerprint(1))
        await editor.open(url)
        guard let document = editor.document else {
            throw EditorFixture.FixtureError.notOpened
        }
        return document
    }

    func makePreview(project: URL = Self.project) -> MarkdownPreviewViewModel {
        let parses = parses
        let sleeper = sleeper
        let preview = MarkdownPreviewViewModel(
            editor: editor,
            project: project,
            services: EditorPreviewServices(images: images, externalURLs: externalURLs),
            sleep: { try await sleeper.sleep($0) },
            parse: { text in
                parses.withLock { $0.append(ParseCall(text: text, onMainThread: pthread_main_np() != 0)) }
                return MarkdownBlockParser.parse(text)
            }
        )
        let openedFiles = openedFiles
        preview.onOpenFile = { url in
            openedFiles.record(url)
        }
        return preview
    }

    var parseCalls: [ParseCall] {
        parses.withLock { $0 }
    }
}
