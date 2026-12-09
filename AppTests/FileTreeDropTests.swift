import CoreKit
import Foundation
@testable import Kite
import Testing

/// Files dropped on the file tree, over fakes (FR-TREE-24 to FR-TREE-26). Tree: `/project` holds folder `src` (with
/// `main.swift`) and `README.md`.
@MainActor
struct FileTreeDropTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let src = URL(filePath: "/project/src", directoryHint: .isDirectory)
    private let fixture = WorkspaceFixture()

    private func dropped(_ names: String...) -> [URL] {
        names.map { URL(filePath: "/elsewhere/\($0)") }
    }

    /// A workspace with its root listed; copies show up in the fake lister, except `hidden` ones.
    private func workspace(hiding hidden: Set<String> = []) async -> WorkspaceViewModel {
        let lister = fixture.lister
        let (root, src) = (root, src)
        let rootNodes = [FileNodeFactory.folder("src", in: root), FileNodeFactory.file("README.md", in: root)]
        let srcNodes = [FileNodeFactory.file("main.swift", in: src)]
        await lister.setChildren(rootNodes, of: root)
        await lister.setChildren(srcNodes, of: src)
        let copies = CopiedNodes()
        await fixture.importer.setOnCopy { copy in
            guard !hidden.contains(copy.lastPathComponent) else { return }
            let folder = copy.deletingLastPathComponent()
            let isInSource = folder.lastPathComponent == "src"
            let added = await copies.add(FileNodeFactory.file(copy.lastPathComponent, in: isInSource ? src : root))
            await lister.setChildren((isInSource ? srcNodes : rootNodes) + added, of: isInSource ? src : root)
        }
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.tree.loadRoot()
        return workspace
    }

    private actor CopiedNodes {
        private var nodes: [FileNode] = []

        func add(_ node: FileNode) -> [FileNode] {
            nodes.append(node)
            return nodes
        }
    }

    private func names(_ workspace: WorkspaceViewModel) -> [String] {
        workspace.tree.rows.map(\.node.name)
    }

    // MARK: Target

    @Test func theRowUnderThePointerDecidesTheFolder() async throws {
        let workspace = await workspace()
        try await workspace.tree.toggleExpansion(of: #require(workspace.tree.rows.first).node)
        let rows = workspace.tree.rows
        #expect(names(workspace) == ["src", "main.swift", "README.md"])
        #expect(TreeDropTarget.at(0, in: rows, root: root).folder == src)
        #expect(TreeDropTarget.at(1, in: rows, root: root).folder == src)
        #expect(TreeDropTarget.at(2, in: rows, root: root).folder == root)
        #expect(TreeDropTarget.at(nil, in: rows, root: root).folder == root)
        #expect(TreeDropTarget.at(9, in: rows, root: root).folder == root)

        let target = TreeDropTarget.at(1, in: rows, root: root)
        #expect(rows.map { target.covers($0, root: root) } == [true, true, false])
        let whole = TreeDropTarget.at(nil, in: rows, root: root)
        #expect(whole.isRoot(root) && !rows.contains { whole.covers($0, root: root) })
    }

    /// FR-TREE-24: a link to a folder counts as a file (as in the context menu, FR-TREE-14), also now that the tree
    /// opens it as a folder (FIXBASICS): the drop goes to its parent and nothing springs open.
    @Test func aLinkToAFolderTakesTheDropInItsParent() {
        let link = FileNode(
            url: root.appending(path: "linked", directoryHint: .isDirectory), name: "linked", isDirectory: true,
            isHidden: false, isSymlink: true, isPackage: false
        )
        #expect(link.isExpandable)
        let target = TreeDropTarget.at(0, in: [FileTreeRow(node: link, depth: 0, isExpanded: false)], root: root)
        #expect(target.folder == root)
        #expect(target.collapsed == nil)
    }

    // MARK: Spring opening

    @Test func aCollapsedFolderOpensAfterTheHoverAndNotWhenTheDragMovedOn() async {
        let workspace = await workspace()
        let (ticks, tick) = AsyncStream.makeStream(of: Void.self)
        let drops = FileTreeDropViewModel(
            root: root, tree: workspace.tree, importer: fixture.importer, errors: workspace.errors,
            logger: WorkspaceFixture.logger
        ) { delay in
            #expect(delay == Timing.treeSpringOpenDelay)
            for await _ in ticks {
                return
            }
            throw CancellationError()
        }
        drops.hover(overRow: 0)
        drops.hover(overRow: 1) // README.md: the wait for src ends.
        #expect(drops.target?.folder == root)
        #expect(!workspace.tree.isExpanded(src))

        drops.hover(overRow: 0)
        tick.yield()
        tick.yield()
        #expect(await Poll.until { workspace.tree.isExpanded(src) && names(workspace).contains("main.swift") })
        drops.endHover()
        #expect(drops.target == nil)
    }

    // MARK: Copy

    @Test func aDropCopiesOpensTheFolderAndSelectsTheFirstCopy() async {
        let workspace = await workspace()
        await workspace.actions.drops.drop(dropped("a.txt", "b.txt"), into: src).value
        #expect(await fixture.importer.calls == [
            .init(name: "a.txt", folder: src, policy: .refuse), .init(name: "b.txt", folder: src, policy: .refuse),
        ])
        #expect(names(workspace) == ["src", "main.swift", "a.txt", "b.txt", "README.md"])
        #expect(workspace.selection?.lastPathComponent == "a.txt")
        #expect(workspace.errorMessage == nil)
    }

    @Test(arguments: [(FileImportChoice.replace, FileImportPolicy.replace), (.keepBoth, .keepBoth)])
    func aTakenNameAsksAndTheAnswerDecides(choice: FileImportChoice, policy: FileImportPolicy) async {
        let workspace = await workspace()
        await fixture.importer.setTaken(["a.txt"])
        let drops = workspace.actions.drops
        let drop = drops.drop(dropped("a.txt", "b.txt"), into: root)
        #expect(await Poll.until { drops.prompter.question != nil })
        #expect(drops.prompter.question?.name == "a.txt")
        #expect(drops.prompter.question?.folderName == "project")
        #expect(drops.prompter.question?.hasMore == true)
        drops.prompter.answer(choice)
        await drop.value
        #expect(await fixture.importer.calls.map(\.policy) == [.refuse, policy, .refuse])
        #expect(workspace.errorMessage == nil)
    }

    @Test func applyToAllAsksOnce() async {
        let workspace = await workspace()
        await fixture.importer.setTaken(["a.txt", "b.txt"])
        let drops = workspace.actions.drops
        let drop = drops.drop(dropped("a.txt", "b.txt"), into: root)
        #expect(await Poll.until { drops.prompter.question != nil })
        drops.prompter.appliesToAll = true
        drops.prompter.answer(.keepBoth)
        await drop.value
        #expect(await fixture.importer.calls.map(\.policy) == [.refuse, .keepBoth, .keepBoth])
    }

    @Test func cancelStopsTheDropAndSaysWhatWasCopied() async {
        let workspace = await workspace()
        await fixture.importer.setTaken(["b.txt"])
        let drops = workspace.actions.drops
        let drop = drops.drop(dropped("a.txt", "b.txt", "c.txt"), into: root)
        #expect(await Poll.until { drops.prompter.question != nil })
        drops.prompter.dismissed(drops.prompter.question?.id)
        await drop.value
        #expect(await fixture.importer.calls.map(\.name) == ["a.txt", "b.txt"])
        #expect(workspace.errors.error as? FileImportReport == FileImportReport(total: 3, copied: 1, failure: nil))
        #expect(workspace.errors.isNotice)
        #expect(workspace.selection?.lastPathComponent == "a.txt")
    }

    @Test func aFailedItemIsReportedAndTheOthersAreCopied() async {
        let workspace = await workspace()
        let failed = URL(filePath: "/elsewhere/a.txt")
        await fixture.importer.setFailure(.permissionDenied(failed), for: "a.txt")
        let drops = workspace.actions.drops
        await drops.drop(dropped("a.txt", "b.txt"), into: root).value
        #expect(workspace.errors.error as? FileImportReport == FileImportReport(
            total: 2, copied: 1, failure: .permissionDenied(failed)
        ))
        #expect(!workspace.errors.isNotice)
        #expect(workspace.selection?.lastPathComponent == "b.txt")

        await drops.drop(dropped("c.txt"), into: root).value
        #expect(!(workspace.errors.error is FileImportReport), "the next drop takes the old report away")
    }

    /// The copy is on disk but has no row: the banner says which option hides it.
    @Test func anIgnoredCopyIsNamedInTheBanner() async {
        let workspace = await workspace(hiding: ["data.csv"])
        let copy = root.appending(path: "data.csv", directoryHint: .notDirectory)
        let checker = FakeIgnoreChecker(ignored: [copy])
        await workspace.tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        let drops = workspace.actions.drops
        await drops.drop(dropped("data.csv", "b.txt"), into: root).value
        #expect(workspace.errors.error as? FileImportReport == FileImportReport(
            total: 2, copied: 2, failure: nil, hiddenNames: ["data.csv"], hidingRules: [.gitignore]
        ))
        #expect(workspace.errors.isNotice)
        #expect(workspace.selection?.lastPathComponent == "b.txt")
    }

    /// A file with the hidden flag has no dot in front; only Show Hidden Files can hide it.
    @Test func aCopyThatIsNotIgnoredIsAHiddenFile() async {
        let workspace = await workspace(hiding: ["flagged.txt"])
        await workspace.actions.drops.drop(dropped("flagged.txt"), into: root).value
        #expect((workspace.errors.error as? FileImportReport)?.hidingRules == [.hiddenFiles])
    }

    @Test func aHiddenAndIgnoredCopyNamesBothOptions() async {
        let workspace = await workspace(hiding: [".env"])
        let copy = root.appending(path: ".env", directoryHint: .notDirectory)
        let checker = FakeIgnoreChecker(ignored: [copy])
        await workspace.tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        let drops = workspace.actions.drops
        await drops.drop(dropped(".env"), into: root).value
        let report = workspace.errors.error as? FileImportReport
        #expect(report?.hidingRules == [.hiddenFiles, .gitignore])
        #expect(workspace.selection == nil)
    }
}
