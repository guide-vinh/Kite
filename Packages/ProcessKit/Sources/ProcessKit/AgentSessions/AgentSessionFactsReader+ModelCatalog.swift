import Foundation

/// The context window of a Claude model, from the newest `cache/model-catalog/*.json` (re-read only when that file
/// changes). An unknown model, or no catalog, has no window: nothing is guessed.
extension AgentSessionFactsReader {
    func modelWindow(_ model: String, config: URL) -> Int? {
        newestCatalog(config: config)?.window(forModel: model)
    }

    private func newestCatalog(config: URL) -> ClaudeModelCatalog? {
        let folder = Self.catalogFolder.reduce(config) { $0.appending(path: $1, directoryHint: .isDirectory) }
        do throws(AgentSessionFactsError) {
            let files = try fileReader.contents(
                ofDirectory: folder,
                limit: ProcessKitLimits.agentModelCatalogFilesListed
            )
            .filter { $0.pathExtension == Self.catalogExtension }
            var newest: (file: URL, stamp: AgentFileStamp)?
            for file in files {
                let stamp = try fileReader.stamp(of: file)
                if stamp.modified > newest?.stamp.modified ?? .distantPast {
                    newest = (file, stamp)
                }
            }
            guard let newest else {
                throw .missing
            }
            return try catalog(newest.file, stamp: newest.stamp)
        } catch {
            log.record(.failed(.claudeModelCatalog, error))
            return nil
        }
    }

    private func catalog(_ file: URL, stamp: AgentFileStamp) throws(AgentSessionFactsError) -> ClaudeModelCatalog {
        let path = file.path(percentEncoded: false)
        if let catalog, catalog.path == path, catalog.value.stamp == stamp {
            return catalog.value.value
        }
        let data = try fileReader.contents(of: file, maxBytes: ProcessKitLimits.agentModelCatalogMaxBytes)
        guard let parsed = ClaudeModelCatalog(data: data) else {
            throw .malformed
        }
        catalog = (path, AgentStampedValue(stamp: stamp, value: parsed))
        return parsed
    }
}
