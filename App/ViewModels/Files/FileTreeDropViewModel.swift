import CoreKit
import Foundation
import Observation
import os

/// Files dragged from Finder (or another app) onto the file tree (FR-TREE-24 to FR-TREE-26): the folder they would go
/// into while they hover, a collapsed folder opening after a short hover, and the copies after the drop.
///
/// Drops are handled one after another. Every item is tried; a taken name asks (`prompter`) and Cancel ends the drop.
/// Then the first copy is selected, its folder opened, and `FileImportReport` says what the tree does not show.
@MainActor
@Observable
final class FileTreeDropViewModel {
    typealias Sleep = @Sendable (Duration) async throws -> Void

    /// Where the files under the pointer would go; `nil` while nothing is dragged over the tree.
    private(set) var target: TreeDropTarget?
    let prompter = FileImportPrompter()

    /// Selects a URL in the workspace (set with `FileTreeActionsViewModel.onSelect`).
    @ObservationIgnored var onSelect: (@MainActor (URL?) -> Void)?

    @ObservationIgnored let root: URL
    @ObservationIgnored private let tree: FileTreeViewModel
    @ObservationIgnored private let importer: any FileImporting
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private let sleep: Sleep
    @ObservationIgnored private var springOpening: Task<Void, Never>?
    @ObservationIgnored private var lastDrop: Task<Void, Never>?

    init(
        root: URL,
        tree: FileTreeViewModel,
        importer: any FileImporting,
        errors: WorkspaceErrorReporter,
        logger: Logger,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.root = root
        self.tree = tree
        self.importer = importer
        self.errors = errors
        self.logger = logger
        self.sleep = sleep
    }

    // MARK: Hover

    /// The drag is over the tree row at `index` (`nil`: the empty area).
    func hover(overRow index: Int?) {
        let hovered = TreeDropTarget.at(index, in: tree.rows, root: root)
        guard hovered != target else { return }
        target = hovered
        springOpening?.cancel()
        springOpening = hovered.collapsed.map { folder in
            Task { [weak self, sleep] in
                do {
                    try await sleep(Timing.treeSpringOpenDelay)
                } catch {
                    return // The drag moved on.
                }
                await self?.springOpen(folder)
            }
        }
    }

    /// The drag left the tree or ended.
    func endHover() {
        target = nil
        springOpening?.cancel()
        springOpening = nil
    }

    private func springOpen(_ folder: FileNode) async {
        guard target?.collapsed == folder, !tree.isExpanded(folder.url) else { return }
        await tree.toggleExpansion(of: folder)
    }

    // MARK: Drop

    /// Copies `items` into `folder`, after any earlier drop. With `copyWord` (the tree's Paste and Duplicate), an item
    /// already in `folder` is copied beside itself under a copy name. Returns the work (awaited by tests).
    @discardableResult
    func drop(_ items: [URL], into folder: URL, copyWord: String? = nil) -> Task<Void, Never> {
        let earlier = lastDrop
        let task = Task {
            await earlier?.value
            await self.copy(items, into: folder, copyWord: copyWord)
        }
        lastDrop = task
        return task
    }

    private func copy(_ items: [URL], into folder: URL, copyWord: String?) async {
        prompter.appliesToAll = false
        if errors.error is FileImportReport {
            errors.dismiss() // About an earlier drop.
        }
        var copies: [URL] = []
        var failure: FileSystemError?
        var standing: FileImportPolicy?
        for (index, item) in items.enumerated() {
            let ownFolder = DirectoryKey(item.deletingLastPathComponent()) == DirectoryKey(folder)
            let duplicate = copyWord.flatMap { ownFolder ? FileImportPolicy.duplicate(word: $0) : nil }
            let first = duplicate ?? standing ?? .refuse
            do throws(FileSystemError) {
                try await copies.append(importer.copy(item, into: folder, root: root, policy: first))
            } catch .nameTaken where standing == nil {
                let question = FileImportQuestion(
                    name: item.lastPathComponent, folderName: folder.lastPathComponent, hasMore: index + 1 < items.count
                )
                guard let policy = await Self.policy(for: prompter.ask(question)) else { break }
                standing = prompter.appliesToAll ? policy : nil
                do throws(FileSystemError) {
                    try await copies.append(importer.copy(item, into: folder, root: root, policy: policy))
                } catch {
                    failure = failure ?? error
                }
            } catch {
                failure = failure ?? error
            }
        }
        logger
            .info("Drop on the file tree: \(copies.count, privacy: .public) of \(items.count, privacy: .public) copied")
        await show(copies, total: items.count, failure: failure)
    }

    private static func policy(for choice: FileImportChoice) -> FileImportPolicy? {
        switch choice {
        case .replace: .replace
        case .keepBoth: .keepBoth
        case .cancel: nil
        }
    }

    /// Opens the folder, selects the first copy that has a row and reports the rest.
    private func show(_ copies: [URL], total: Int, failure: FileSystemError?) async {
        var hidden: [URL] = []
        if let first = copies.first {
            await tree.reveal(first)
            hidden = copies.filter { tree.row(at: $0) == nil }
            if let shown = copies.lazy.compactMap({ self.tree.row(at: $0) }).first {
                if shown.node.url != first {
                    await tree.reveal(shown.node.url)
                }
                onSelect?(shown.node.url)
            }
        }
        let rules = await tree.hidingRules(of: hidden)
        let report = FileImportReport(
            total: total, copied: copies.count, failure: failure,
            hiddenNames: rules.isEmpty ? [] : hidden.map(\.lastPathComponent), hidingRules: rules
        )
        if let report {
            errors.report(report, isNotice: report.isNotice)
        }
    }
}
