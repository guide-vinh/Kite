import CoreKit
import EditorKit
import Foundation
import Observation
import os

/// The editor of one editor tab: the open text document (or the notice shown instead of it), saving, and live
/// handling of changes made on disk by other programs (`EditorViewModel+DiskChanges`).
///
/// Loading and saving run off the main actor in the injected `TextFileServicing`. A generation counter makes sure a
/// slow load for an older selection never replaces a newer one. Errors go to the workspace's banner.
@MainActor
@Observable
final class EditorViewModel {
    /// The open text file; `nil` when the selection is not an openable text file.
    var document: EditorDocument?
    /// Shown instead of the editor when the selected file cannot be shown (binary, too large, not found).
    var notice: EditorNotice?
    /// The open image (FR-EDIT-38), shown read-only instead of the binary notice; `nil` for any other selection.
    var image: ImagePreviewViewModel?
    /// A save is writing the file.
    private(set) var isSaving = false
    /// This tab's soft wrap from View > Soft Wrap; `nil` follows Settings > Editor > Soft wrap by default.
    var softWrapOverride: Bool?

    @ObservationIgnored let service: any TextFileServicing
    /// Decodes the image formats the editor area previews (`EditorViewModel+Image`).
    @ObservationIgnored let images: any ImageFileLoading
    @ObservationIgnored let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger
    @ObservationIgnored private let settings: any SettingsStore
    /// The named pasteboard of this editor's Copy and Paste (`EditorConfiguration.pasteboardName`).
    @ObservationIgnored private let clipboardName: String?
    /// The shared code font settings (observed by the view that builds the configuration, so a size change made in
    /// any window re-renders every open editor).
    @ObservationIgnored let appearance: AppearanceSettingsViewModel
    /// Incremented per `open(_:)`, so a slow load for an older selection never overwrites a newer one.
    @ObservationIgnored private var generation = 0
    /// A disk check was requested while a save was writing; it runs once the save has stored its fingerprint.
    @ObservationIgnored var needsDiskCheck = false

    init(
        service: any TextFileServicing,
        images: any ImageFileLoading,
        settings: any SettingsStore,
        appearance: AppearanceSettingsViewModel,
        errors: WorkspaceErrorReporter,
        logger: Logger,
        clipboardName: String? = nil
    ) {
        self.clipboardName = clipboardName
        self.service = service
        self.images = images
        self.settings = settings
        self.appearance = appearance
        self.errors = errors
        self.logger = logger
    }

    /// The open document has unsaved changes.
    var isDirty: Bool {
        document?.buffer.isDirty ?? false
    }

    /// File > Save is available: a writable document that is dirty or was deleted on disk (Save recreates it,
    /// `recreate`), no save in progress, and no "changed on disk" banner waiting for Reload or Keep Mine (FR-EDIT-08:
    /// only Keep Mine lets a save overwrite).
    var canSave: Bool {
        guard let document, !isSaving else {
            return false
        }
        return (document.buffer.isDirty || document.isDeletedOnDisk) && !document.isReadOnly
            && document.pendingExternalChange == nil
    }

    /// The open file's name; `nil` without a document.
    var fileName: String? {
        document?.url.lastPathComponent
    }

    /// Opens `url` in the editor (`nil` closes the document). Returns whether Get Info applies to the selection:
    /// text files (the header's Info button), binaries, files too large to load and folders; not a missing file or
    /// a read error. Reselecting the open file keeps its buffer.
    @discardableResult
    func open(_ url: URL?) async -> Bool {
        generation += 1
        let current = generation
        guard let url else {
            show(nil, notice: nil)
            return false
        }
        if isOpen(url) {
            return true
        }
        switch await loadImage(url) {
        case let .preview(preview):
            guard current == generation else { return false }
            show(preview)
            return true
        case .undecodable:
            guard current == generation else { return false }
            show(nil, notice: .imageUndecodable)
            return true
        case .notAnImage:
            break
        }
        do throws(TextFileError) {
            let result = try await service.load(url, limits: Limits.textFiles)
            guard current == generation else { return false }
            apply(result, for: url)
            return true
        } catch {
            guard current == generation else { return false }
            return openFailed(error, url: url)
        }
    }

    /// Writes the buffer to disk in the document's format. Returns whether it was saved; a failure is shown in the
    /// banner and the document stays dirty. Edits typed while the write runs keep the document dirty. Nothing is
    /// written while the "changed on disk" banner is shown; when the disk copy changed since the editor's fingerprint
    /// the service refuses, and the banner appears instead of an error.
    @discardableResult
    func save() async -> Bool {
        guard let document else {
            return false
        }
        guard canSave else {
            return false
        }
        isSaving = true
        cleanUpBeforeSaving(document)
        let saved = document.isDeletedOnDisk ? await recreate(document) : await write(document)
        isSaving = false
        if needsDiskCheck {
            needsDiskCheck = false
            await checkDisk()
        }
        return saved
    }

    /// The editor configuration for `document`: font family (the terminal's) and editor size from the shared,
    /// observable `AppearanceSettingsViewModel` (live in every window), tab width from Settings, soft wrap from this
    /// tab (`wrapsLines`), Show Whitespace and auto-close from the shared editor options, editability and
    /// highlighting from the document, colors from `palette`.
    func configuration(for document: EditorDocument, palette: SyntaxPalette) -> EditorConfiguration {
        EditorConfiguration(
            fontName: appearance.terminalFontName,
            fontSize: appearance.editorFontSize,
            tabWidth: settings.value(for: AppSettings.editorTabWidth),
            wrapsLines: wrapsLines,
            isEditable: !document.isReadOnly,
            language: document.language,
            palette: palette,
            highlightsSyntax: document.highlightsSyntax,
            showsWhitespace: appearance.editor.showsWhitespace,
            autoClosesBrackets: appearance.editor.autoClosesBrackets,
            pasteboardName: clipboardName
        )
    }

    /// Whether `url` names the open document or image (standardized, so `a/./b` and `a/b` match).
    func isOpen(_ url: URL?) -> Bool {
        guard let url, let openURL = document?.url ?? image?.url else {
            return false
        }
        return openURL.standardizedFileURL == url.standardizedFileURL
    }

    // MARK: Internal (shared with the disk-change extension)

    /// Applies a load result for `url`: a text snapshot becomes the document, anything else a notice.
    func apply(_ result: TextFileLoadResult, for url: URL) {
        switch result {
        case let .text(snapshot):
            show(makeDocument(snapshot, url: url), notice: nil)
        case .binary:
            show(nil, notice: .binary)
        case .tooLarge:
            show(nil, notice: .tooLarge(limit: Limits.maxLoadableFileSize))
        }
    }

    func show(_ newDocument: EditorDocument?, notice newNotice: EditorNotice?) {
        document = newDocument
        notice = newNotice
        image = nil
    }

    // MARK: Private

    private func makeDocument(_ snapshot: TextDocumentSnapshot, url: URL) -> EditorDocument {
        let firstLine = snapshot.text.prefix(Limits.editorFirstLineScanLength).prefix { $0 != "\n" }
        let language = SyntaxLanguage.detect(fileName: url.lastPathComponent, firstLine: String(firstLine))
        return EditorDocument(
            url: url,
            buffer: EditorBuffer(text: snapshot.text),
            language: language,
            format: snapshot.format,
            fingerprint: snapshot.fingerprint,
            readOnlyReason: snapshot.readOnlyReason
        )
    }

    /// A folder shows Get Info without a notice; a missing file shows the "not found" notice; other errors go to
    /// the banner.
    private func openFailed(_ error: TextFileError, url: URL) -> Bool {
        switch error {
        case .isDirectory:
            show(nil, notice: nil)
            return true
        case .notFound:
            show(nil, notice: .notFound)
            return false
        default:
            logger.error("Could not open \(url.path(percentEncoded: false), privacy: .private) in the editor")
            show(nil, notice: nil)
            errors.report(error)
            return false
        }
    }

    private func write(_ document: EditorDocument) async -> Bool {
        let buffer = document.buffer
        let changeCount = buffer.changeCount
        let text = buffer.text
        do throws(TextFileError) {
            let fingerprint = try await service.save(
                text, to: document.url, format: document.format, expected: document.fingerprint
            )
            guard self.document?.buffer === buffer else {
                return true // Another file was opened meanwhile; this one is saved.
            }
            self.document?.fingerprint = fingerprint
            self.document?.pendingExternalChange = nil
            buffer.markSaved(changeCount: changeCount, text: text)
            return true
        } catch .changedOnDisk {
            logger.info("Save refused: the open file changed on disk")
            await saveRefusedAsChanged(buffer)
            return false
        } catch {
            logger.error("Could not save \(document.url.path(percentEncoded: false), privacy: .private)")
            errors.report(error)
            return false
        }
    }
}
