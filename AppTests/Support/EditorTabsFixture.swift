import CoreKit
import Foundation
@testable import Kite

/// An `EditorTabsViewModel` over fakes: text files `a.swift` … `e.swift` in `/project/src` (Get Info known for each
/// and for the folder), an in-memory settings store, and the selection moves recorded.
@MainActor
struct EditorTabsFixture {
    static let project = URL(filePath: "/project", directoryHint: .isDirectory)
    static let folder = EditorFixture.folder
    static let names = ["a.swift", "b.swift", "c.swift", "d.swift", "e.swift"]

    let service = FakeTextFileService()
    let images = FakeImageFileLoader()
    let externalURLs = FakeExternalURLOpener()
    let store: FakeSettingsStore
    let errors = WorkspaceErrorReporter()
    let prompter = UnsavedChangesPrompter()
    let detail: FileDetailViewModel
    let tabs: EditorTabsViewModel
    /// The URLs activated tabs moved the selection to.
    let selections = CallRecorder<URL>()

    /// `appearance`: the shared settings model (a second fixture given the same one is a second window); a new one
    /// over `store` when `nil`.
    init(
        project: URL = Self.project, store: FakeSettingsStore = FakeSettingsStore(),
        appearance: AppearanceSettingsViewModel? = nil
    ) {
        self.store = store
        var infos = [Self.folder: FileInfo(url: Self.folder, isDirectory: true, size: 0, modificationDate: nil)]
        for name in Self.names {
            let url = Self.file(name)
            infos[url] = FileInfo(url: url, isDirectory: false, size: 1, modificationDate: nil)
        }
        detail = FileDetailViewModel(
            provider: FakeFileInfoProvider(infos: infos), errors: errors, logger: WorkspaceFixture.logger
        )
        tabs = EditorTabsViewModel(
            project: project, service: service,
            previews: EditorPreviewServices(images: images, externalURLs: externalURLs), settings: store,
            appearance: appearance
                ?? AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier()),
            detail: detail, prompter: prompter, errors: errors, logger: WorkspaceFixture.logger
        )
        let selections = selections
        tabs.onActivate = { url in
            selections.record(url)
        }
        for (index, name) in Self.names.enumerated() {
            service.setText(
                "\(name)\n",
                at: Self.file(name),
                fingerprint: FakeTextFileService.fingerprint(Int64(index))
            )
        }
        service.setLoad(.failure(.isDirectory(path: Self.folder.path(percentEncoded: false))), for: Self.folder)
    }

    static func file(_ name: String) -> URL {
        folder.appending(path: name, directoryHint: .notDirectory)
    }

    /// Opens `names` one after another (`mode` each) and returns their tabs' URLs.
    func open(_ names: [String], mode: EditorTabsViewModel.OpenMode = .permanent) async {
        for name in names {
            await tabs.open(Self.file(name), mode: mode)
        }
    }

    /// Opens `names` one after another like single clicks (`openFromSelection`, following the preview tab setting).
    func select(_ names: [String]) async {
        for name in names {
            await tabs.openFromSelection(Self.file(name))
        }
    }

    /// Turns Settings › General › "Use preview tab" on or off (read at the next open).
    func setUsesPreviewTab(_ isOn: Bool) {
        store.set(isOn, for: AppSettings.editorUsesPreviewTab)
    }

    /// The strip as file names, in order.
    var strip: [String] {
        tabs.tabs.map(\.fileName)
    }

    /// The active tab's file name.
    var active: String? {
        tabs.activeTab?.fileName
    }

    /// The tab for `name`.
    func tab(_ name: String) throws -> EditorTab {
        guard let tab = tabs.tab(for: Self.file(name)) else {
            throw FixtureError.noTab(name)
        }
        return tab
    }

    /// Types `text` into `name`'s tab through a hosted editor (making it dirty) and returns the editor, which the
    /// caller closes.
    func type(_ text: String, into name: String) throws -> HostedEditor {
        let tab = try tab(name)
        guard let document = tab.editor.document, let hosted = HostedEditor(document: document, editor: tab.editor)
        else {
            throw FixtureError.noTextView
        }
        hosted.type(text)
        return hosted
    }

    enum FixtureError: Error {
        case noTab(String)
        case noTextView
    }
}
