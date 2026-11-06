import CoreKit
import Foundation

/// Reads one diff tab's content: the service calls and all parsing, row building and word emphasis. Run it off the main
/// thread (`DiffTabViewModel` does). Errors become `.failed` so they show in the tab.
struct DiffTabLoader: Sendable {
    let diff: any GitDiffProviding
    let text: any TextFileServicing
    let repository: URL

    func load(_ key: DiffTabKey, url: URL) async -> DiffContent {
        guard let request = key.request else {
            return await conflict(url: url)
        }
        do throws(GitError) {
            let result = try await diff.diff(request, in: repository)
            if result == .unmerged {
                return await conflict(url: url) // It became conflicted since the status was read.
            }
            let sizes = try await diff.sizes(request, in: repository)
            return DiffContentBuilder.content(
                result: result, sizes: sizes, side: key.side, fileName: url.lastPathComponent,
                originalPath: key.originalPath
            )
        } catch {
            return DiffContent(body: .failed(error.errorDescription ?? ""))
        }
    }

    /// Whether `url` is there. A file that cannot be checked counts as there: opening it reports why it cannot be read.
    func fileExists(_ url: URL) async -> Bool {
        do throws(TextFileError) {
            return try await text.fingerprint(of: url) != nil
        } catch {
            return true
        }
    }

    private func conflict(url: URL) async -> DiffContent {
        do throws(TextFileError) {
            switch try await text.load(url, limits: Limits.textFiles) {
            case let .text(snapshot):
                if snapshot.readOnlyReason == .tooLargeToEdit {
                    return conflictTooLarge(size: Int64(snapshot.text.utf8.count))
                }
                return DiffContentBuilder.conflict(text: snapshot.text, fileName: url.lastPathComponent)
            case let .binary(size):
                return DiffContent(body: .binary(old: nil, new: size), notes: [.conflict, .binary])
            case let .tooLarge(size):
                return conflictTooLarge(size: size)
            }
        } catch {
            if case .notFound = error {
                return DiffContent(body: .noConflictMarkers, notes: [.conflict]) // Deleted on one side.
            }
            return DiffContent(body: .failed(error.errorDescription ?? ""))
        }
    }

    private func conflictTooLarge(size: Int64) -> DiffContent {
        var content = DiffContentBuilder.large(exceedsLimit: true, size: size)
        content.notes.insert(.conflict, at: 0)
        return content
    }
}
