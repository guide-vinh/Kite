import Foundation

/// What the discard card says (git spec §5; brief 29B round 2 for the fallback and mixed copy). Pure.
struct GitDiscardCard: Sendable, Equatable {
    let title: String
    let message: String
    let action: String
    /// The file list in the strip; empty for one file, which the title and the sentence already name.
    let files: [GitChangeRow]
    /// The line under the strip when it holds more files than it shows; they are reached by scrolling.
    let moreFiles: String?

    init(request: GitDiscardRequest, bundle: Bundle = .main, locale: Locale = .current) {
        let text = Text(bundle: bundle, locale: locale)
        let rows = request.rows
        files = rows.count > 1 ? rows : []
        let hidden = files.count - Limits.switchConflictRows
        moreFiles = hidden > 0 ? GitChangesText.discardMore(hidden, bundle: bundle, locale: locale) : nil
        if request.tracked.isEmpty {
            title = text.trashTitle(request.untracked)
            message = text.trashMessage(request.untracked)
            action = text.string("git.discard.untracked.action")
        } else {
            title = text.discardTitle(request)
            message = text.discardMessage(request)
            action = text.string("git.discard.action")
        }
    }

    /// The card's strings in one language.
    private struct Text {
        let bundle: Bundle
        let locale: Locale

        func string(_ key: String.LocalizationValue) -> String {
            String(localized: key, table: "Git", bundle: bundle, locale: locale)
        }

        func trashTitle(_ rows: [GitChangeRow]) -> String {
            guard rows.count == 1, let row = rows.first else {
                return GitChangesText.trashTitleMany(rows.count, bundle: bundle, locale: locale)
            }
            return GitChangesText.trashTitle(row.baseName, bundle: bundle, locale: locale)
        }

        func trashMessage(_ rows: [GitChangeRow]) -> String {
            guard rows.count == 1, let row = rows.first else {
                return string("git.discard.untracked.message.many")
            }
            return GitChangesText.trashMessage(row.path, bundle: bundle, locale: locale)
        }

        func discardTitle(_ request: GitDiscardRequest) -> String {
            guard let row = request.countedRow else {
                return GitChangesText.discardTitleMany(request.rows.count, bundle: bundle, locale: locale)
            }
            return GitChangesText.discardTitle(row.baseName, bundle: bundle, locale: locale)
        }

        func discardMessage(_ request: GitDiscardRequest) -> String {
            guard let row = request.countedRow else {
                return string(request.untracked.isEmpty ? "git.discard.message.many" : "git.discard.message.mixed")
            }
            guard let counts = request.counts else {
                return GitChangesText.discardMessageNoCounts(row.path, bundle: bundle, locale: locale)
            }
            return GitChangesText.discardMessage(counts, path: row.path, bundle: bundle, locale: locale)
        }
    }
}
