import SwiftUI

/// A diff tab's body when there are no lines to show (spec §7, G09): a plate, a title, a sentence, and at most one
/// chip.
/// A short panel drops the sentence, then the plate, as the editor's empty state does.
struct DiffStateView: View {
    let body_: DiffBody
    let isFileMissing: Bool
    let onOpenInFinder: @MainActor @Sendable () -> Void
    let onOpenReadOnly: @MainActor @Sendable () -> Void
    let onRetry: @MainActor @Sendable () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        ViewThatFits(in: .vertical) {
            state(showsMessage: true, showsPlate: true)
            state(showsMessage: false, showsPlate: true)
            state(showsMessage: false, showsPlate: false)
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func state(showsMessage: Bool, showsPlate: Bool) -> some View {
        EmptyStateView(
            style: .compact,
            systemImage: glyph,
            title: title,
            message: showsMessage ? message : nil,
            isMessageSelectable: isFailure,
            action: action,
            showsPlate: showsPlate
        )
    }

    private var isFailure: Bool {
        if case .failed = body_ {
            return true
        }
        return false
    }

    private var glyph: String {
        switch body_ {
        case .binary: SymbolName.diffBinary
        case .large: SymbolName.diffLarge
        case .modeChanged: SymbolName.diffMode
        case .failed: SymbolName.diffFailed
        default: SymbolName.diffEmpty
        }
    }

    private var title: Text {
        switch body_ {
        case .binary: Text("git.diff.binary.title", tableName: "Git")
        case .large(exceedsFileLimit: true):
            Text("git.diff.large.title \(DiffText.size(Limits.maxEditableFileSize, locale: locale))", tableName: "Git")
        case .large: Text("git.diff.large.titleGeneric", tableName: "Git")
        case .modeChanged: Text("git.diff.mode.title", tableName: "Git")
        case .renamedOnly: Text("git.diff.renamedOnly", tableName: "Git")
        case .emptyFile: Text("git.diff.emptyFile", tableName: "Git")
        case .noConflictMarkers: Text("git.diff.conflict.noMarkers", tableName: "Git")
        case .failed: Text("git.diff.failed.title", tableName: "Git")
        case .noChanges, .loading, .lines: Text("git.diff.empty", tableName: "Git")
        }
    }

    private var message: Text? {
        switch body_ {
        case let .binary(old, new): Text("git.diff.binary.message \(size(old)) \(size(new))", tableName: "Git")
        case .large: Text("git.diff.large.message", tableName: "Git")
        case .modeChanged(.becameExecutable): Text("git.diff.mode.message", tableName: "Git")
        case .modeChanged(.noLongerExecutable): Text("git.diff.mode.messageNotExecutable", tableName: "Git")
        case .modeChanged(.other): Text("git.diff.mode.messageOther", tableName: "Git")
        case let .failed(failure): Text(verbatim: failure.message(locale: locale))
        case .noChanges: Text("git.diff.empty.message", tableName: "Git") // Why the file is listed (UX2-48).
        default: nil
        }
    }

    private func size(_ bytes: Int64?) -> String {
        bytes.map { DiffText.size($0, locale: locale) } ?? String(
            localized: "git.diff.size.none",
            table: "Git",
            bundle: bundle,
            locale: locale
        )
    }

    private var action: LabeledAction? {
        switch body_ {
        case .binary where !isFileMissing:
            LabeledAction(title: Text("git.diff.binary.action", tableName: "Git"), perform: onOpenInFinder)
        case .large where !isFileMissing:
            LabeledAction(title: Text("git.diff.large.action", tableName: "Git"), perform: onOpenReadOnly)
        case .failed:
            LabeledAction(title: Text("git.diff.failed.retry", tableName: "Git"), perform: onRetry)
        default: nil
        }
    }
}
