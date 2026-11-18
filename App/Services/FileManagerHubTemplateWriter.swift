import Foundation
import os

/// `HubTemplateWriting` on disk, off the main actor. Each file is created whole or not at all and never replaces one
/// that exists: its bytes go to a temporary file in the destination folder, which is then hard-linked to the
/// destination name (the link fails when that name exists, whatever appeared meanwhile) and removed.
actor FileManagerHubTemplateWriter: HubTemplateWriting {
    /// The bundle folder of the template files (`HubTemplateFile.resourceFolder`); `nil` when the bundle lacks it.
    private let templateFolder: URL?
    private let logger: Logger
    /// Prefix of the temporary files (hidden, so a crash leaves nothing a listing shows by default).
    private static let temporaryPrefix = ".kite-template-"

    init(bundle: Bundle, logger: Logger) {
        templateFolder = bundle.url(forResource: HubTemplateFile.resourceFolder, withExtension: nil)
        self.logger = logger
    }

    /// For tests: the template files come from `templateFolder`.
    init(templateFolder: URL?, logger: Logger) {
        self.templateFolder = templateFolder
        self.logger = logger
    }

    func needsSetup(_ hub: URL) async -> Bool {
        let instructions = hub.appending(path: CoordinatorHub.instructionsFileName, directoryHint: .notDirectory)
        return !FileManager.default.fileExists(atPath: instructions.path(percentEncoded: false))
    }

    func writeTemplate(into hub: URL) async throws(HubTemplateError) -> [String] {
        var written: [String] = []
        for file in HubTemplateFile.allCases {
            let contents = try contents(of: file)
            if try create(file.destination(in: hub), with: contents) {
                written.append(file.destinationPath)
            }
        }
        logger.info("Coordinator hub template: \(written.count, privacy: .public) files written")
        return written
    }

    private func contents(of file: HubTemplateFile) throws(HubTemplateError) -> Data {
        guard let source = templateFolder?.appending(path: file.resourceName, directoryHint: .notDirectory),
              let data = FileManager.default.contents(atPath: source.path(percentEncoded: false))
        else {
            throw .resourceMissing(name: file.resourceName)
        }
        return data
    }

    /// Creates `destination` holding `contents`; `false` when it already exists (kept as it is).
    private func create(_ destination: URL, with contents: Data) throws(HubTemplateError) -> Bool {
        let manager = FileManager.default
        let folder = destination.deletingLastPathComponent()
        let path = destination.path(percentEncoded: false)
        guard !manager.fileExists(atPath: path) else {
            return false
        }
        let temporary = folder.appending(
            path: Self.temporaryPrefix + UUID().uuidString, directoryHint: .notDirectory
        )
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            try contents.write(to: temporary, options: .withoutOverwriting)
        } catch {
            throw .writeFailed(path: path)
        }
        defer {
            // The link (or its failure) is all that counts; a temporary file left behind is only clutter.
            try? manager.removeItem(at: temporary)
        }
        do {
            try manager.linkItem(at: temporary, to: destination)
            return true
        } catch {
            guard manager.fileExists(atPath: path) else {
                throw .writeFailed(path: path)
            }
            return false // Created by someone else meanwhile: kept.
        }
    }
}
