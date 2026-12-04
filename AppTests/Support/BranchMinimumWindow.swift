import AppKit
import CoreKit
import Foundation
@testable import Kite

/// A card of the branch popup or the discard card in the real project window at the minimum size of a text size, with
/// the sidebar shown or hidden, more rows than fit, and the parts that can show beside the rows. Frames are from the
/// window's top-leading corner.
@MainActor
struct BranchMinimumWindow {
    /// One state of the card.
    enum Shot: String, CaseIterable, Sendable {
        case listFull = "list-full", create, validation, limit, blocked, loadError = "load-error", everything
        case progress, refused, failed, failedMessage = "failed-message", stash, stashKept = "stash-kept"
        case discardMany = "discard-many", discardLongName = "discard-long-name"

        /// The card shows the list with the field and the footer.
        var isList: Bool {
            switch self {
            case .listFull, .create, .validation, .limit, .blocked, .loadError, .everything: true
            default: false
            }
        }

        /// The card's own list holds more than fits.
        var hasScrollingList: Bool {
            isList || self == .refused || self == .discardMany
        }

        var isDiscard: Bool {
            self == .discardMany || self == .discardLongName
        }
    }

    /// Long enough to wrap in every card.
    static let longBranch = "feature/" + String(repeating: "a-very-long-branch-name-", count: 8) + "end"
    private static let longPath = String(repeating: "some/deep/folder/", count: 40) + "File.swift"
    private static let conflicts = (1 ... 12).map { "Packages/EditorKit/Sources/Conflict\($0).swift" }
    private static let output = (1 ... 30).map { "error: line \($0) of what git said, long enough to wrap in its box" }
        .joined(separator: "\n")
    private static let message = String(
        repeating: "A failure that says a great deal about what went wrong. ",
        count: 40
    )

    let shot: Shot
    let window: BranchSnapshotWindow
    let probe: PopupCardFrameProbe

    var popup: BranchPopupViewModel {
        window.popup
    }

    static func make(
        _ shot: Shot,
        size: UITextSize,
        sidebarShown: Bool = true,
        appearance: NSAppearance.Name = .darkAqua
    ) async -> BranchMinimumWindow? {
        let scale = size.scale
        let probe = PopupCardFrameProbe()
        var options = BranchSnapshotWindow.Options(size: size, appearance: appearance)
        options.contentSize = NSSize(
            width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight)
        )
        options.cardProbe = probe
        options.branches = branches(for: shot)
        options.status = .success(status(for: shot))
        guard let window = await BranchSnapshotWindow(options) else {
            return nil
        }
        if !sidebarShown {
            window.workspace.toolWindows.hide(.files)
            _ = await Poll.until { window.popup.buttonFrameProvider?() == nil }
        }
        let hosted = BranchMinimumWindow(shot: shot, window: window, probe: probe)
        await hosted.prepare()
        return hosted
    }

    private static func branches(for shot: Shot) -> [GitBranch] {
        let count = shot == .limit || shot == .everything ? Limits.branchPopupRows + 12 : 12
        let current = branch("feature/project-rail", isCurrent: true)
        let next = branch(longBranch, isCurrent: false)
        return [current, next] + (1 ... count).map { branch("feature/branch-\($0)", isCurrent: false) }
    }

    private static func branch(_ name: String, isCurrent: Bool) -> GitBranch {
        GitBranch(
            name: name, isCurrent: isCurrent, upstream: nil, lastCommitDate: Date(), subject: "chore: a commit",
            shortOID: "a1b2c3d"
        )
    }

    private static func status(for shot: Shot) -> GitRepositoryStatus {
        switch shot {
        case .blocked, .everything:
            BranchSnapshotWindow.status(
                head: .branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f"), operation: .merging
            )
        case .discardMany:
            GitChangesSample.long
        case .discardLongName:
            GitStatusFactory.status(
                changes: [GitStatusFactory.change(longPath, worktree: .modified)], root: SnapshotProject.root
            )
        default:
            BranchSnapshotWindow.featureStatus
        }
    }

    private func prepare() async {
        switch shot {
        case .listFull, .limit, .blocked:
            await window.open()
        case .create:
            await open(query: "feature/branch")
        case .validation:
            await open(query: "feature/")
        case .loadError:
            await window.open()
            await failReload()
        case .everything:
            await open(query: "feature/")
            await failReload()
        case .discardMany, .discardLongName:
            await requestDiscard()
        case .progress, .refused, .failed, .failedMessage, .stash, .stashKept:
            await prepareSwitchCard()
        }
        await settle()
    }

    private func open(query: String) async {
        await window.open()
        popup.query = query
    }

    /// The rows stay under the error row.
    private func failReload() async {
        window.service.setBranches(.failure(.commandFailed(exitCode: 128)))
        await popup.load()?.value
    }

    private func requestDiscard() async {
        let changes = window.workspace.changes
        _ = await Poll.until { changes.presentation != nil }
        changes.requestDiscard(changes.presentation?.rows(in: .unstaged) ?? [])
        await changes.waitUntilCountsLoad()
    }

    private func prepareSwitchCard() async {
        let refusal = GitError.wouldOverwrite(files: Self.conflicts)
        switch shot {
        case .progress: window.service.hold(commands: true)
        case .failed: window.service.setSwitchFailure(.switchFailed(output: Self.output))
        case .failedMessage: window.service.setSwitchFailure(.branchNotFound(name: Self.message))
        case .stashKept:
            window.service.setSwitchFailure(refusal)
            window.service.setStashFailure(.switchFailedAfterStash)
        default: window.service.setSwitchFailure(refusal)
        }
        await window.open()
        popup.moveToLongBranch()
        popup.confirm()
        if shot == .progress {
            _ = await Poll.until { popup.flow.phase.showsProgress }
            return
        }
        await popup.waitUntilOperationEnds()
        if shot == .stash || shot == .stashKept {
            popup.requestStash()
        }
        if shot == .stashKept {
            popup.confirmStash()
            await popup.waitUntilOperationEnds()
        }
    }

    private func settle() async {
        do {
            try await Task.sleep(for: SnapshotRenderer.settleTime)
        } catch {
            return // Cancelled: the test is ending.
        }
        // The fixed wait alone is not enough under load: the card may still be appearing (as `SnapshotRenderer.capture`
        // waits for). The result is not checked here; the tests check the card itself.
        if let root = window.window.contentView {
            _ = await Poll.until { PopupSettledProbe.isSettled(under: root) }
        }
        window.window.layoutIfNeeded()
    }

    /// The window's content, in the coordinates of the card's frame.
    var bounds: CGRect {
        window.window.contentView?.bounds ?? .zero
    }

    /// The card's own scroll view, from the window's top-leading corner: the SwiftUI one inside the card.
    func cardList() -> (frame: CGRect, content: CGFloat)? {
        guard let card = probe.frame, let contentView = window.window.contentView else {
            return nil
        }
        let lists: [(frame: CGRect, content: CGFloat)] = Self.scrollViews(in: contentView).compactMap { scroll in
            guard !scroll.isHiddenOrHasHiddenAncestor, !(scroll.documentView is NSTextView),
                  !(scroll.documentView is NSTableView)
            else {
                return nil
            }
            let frame = scroll.convert(scroll.bounds, to: nil)
            let height = window.window.contentView?.frame.height ?? 0
            let flipped = CGRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height)
            guard card.insetBy(dx: -1, dy: -1).contains(flipped) else {
                return nil
            }
            return (flipped, scroll.documentView?.frame.height ?? 0)
        }
        return lists.max { $0.frame.height < $1.frame.height }
    }

    /// The query field, from the window's top-leading corner.
    func fieldFrame() -> CGRect? {
        guard let contentView = window.window.contentView,
              let field = Self.fields(in: contentView).first
        else {
            return nil
        }
        let frame = field.convert(field.bounds, to: nil)
        return CGRect(x: frame.minX, y: contentView.frame.height - frame.maxY, width: frame.width, height: frame.height)
    }

    func close() async {
        window.workspace.changes.cancelDiscard()
        await window.close()
    }

    private static func scrollViews(in root: NSView) -> [NSScrollView] {
        (root as? NSScrollView).map { [$0] } ?? [] + root.subviews.flatMap(scrollViews(in:))
    }

    private static func fields(in root: NSView) -> [FocusOnAppearTextField] {
        (root as? FocusOnAppearTextField).map { [$0] } ?? [] + root.subviews.flatMap(fields(in:))
    }
}

private extension BranchPopupViewModel {
    /// Selects the first row that is not the current branch, the long one, wherever the selection started.
    func moveToLongBranch() {
        for _ in 0 ..< content.rows.count {
            moveSelection(by: -1)
        }
        if let index = content.rows.firstIndex(where: { $0.title == BranchMinimumWindow.longBranch }) {
            for _ in 0 ..< index {
                moveSelection(by: 1)
            }
        }
    }
}
