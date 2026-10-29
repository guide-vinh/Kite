import CoreKit
import Foundation
import Observation
import os

/// The main area's details of the file or folder selected in the tree.
@MainActor
@Observable
final class FileDetailViewModel {
    private(set) var content: FileDetailContent = .none

    @ObservationIgnored private let provider: any FileInfoProviding
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    /// Incremented per selection, so a slow read for an older selection never overwrites a newer one.
    @ObservationIgnored private var generation = 0

    init(provider: any FileInfoProviding, errors: WorkspaceErrorReporter, logger: Logger) {
        self.provider = provider
        self.errors = errors
        self.logger = logger
    }

    /// Shows `url`'s details, or the project summary for `nil`. Read errors go to the banner.
    func show(_ url: URL?) async {
        generation += 1
        let current = generation
        guard let url else {
            content = .none
            return
        }
        do {
            let info = try await provider.info(for: url)
            guard current == generation else { return }
            content = .item(FileDetail(info: info))
        } catch {
            guard current == generation else { return }
            logger.error("Could not read file details for \(url.path(percentEncoded: false), privacy: .private)")
            content = .none
            errors.report(error)
        }
    }
}
