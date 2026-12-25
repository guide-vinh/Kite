import CoreKit
import Foundation
@testable import Kite
import Observation
import SwiftUI
import Testing

/// TREESTALL: what a change in the project costs a long Files tree. A `List` whose rows are type-erased walks every row
/// on each change, and equal rows published again update the whole list for nothing.
@MainActor
struct FileTreeUpdateCostTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    @Test func theRowsFirstClickChromeIsNotTypeErased() {
        #expect(!String(reflecting: FirstClickChrome.Body.self).contains("AnyView"))
    }

    @Test func aWriteThatChangesNoRowPublishesNoRows() async {
        let (tree, lister) = await loadedTree()
        #expect(await !publishesRows(tree) { await tree.refresh(root) })
        await lister.setChildren([
            FileNodeFactory.file("a.txt", in: root), FileNodeFactory.file("b.txt", in: root),
        ], of: root)
        #expect(await publishesRows(tree) { await tree.refresh(root) })
        #expect(tree.rows.map(\.node.name) == ["a.txt", "b.txt"])
    }

    private func loadedTree() async -> (FileTreeViewModel, FakeDirectoryLister) {
        let lister = FakeDirectoryLister()
        await lister.setChildren([FileNodeFactory.file("a.txt", in: root)], of: root)
        let tree = FileTreeViewModel(
            root: root, lister: lister, store: FakeSettingsStore(), errors: WorkspaceErrorReporter(),
            logger: WorkspaceFixture.logger
        )
        await tree.loadRoot()
        return (tree, lister)
    }

    /// Whether `change` told the observers of `rows` (the list) to update.
    private func publishesRows(_ tree: FileTreeViewModel, _ change: () async -> Void) async -> Bool {
        let (changes, sink) = AsyncStream.makeStream(of: Void.self)
        withObservationTracking { _ = tree.rows } onChange: { sink.yield() }
        await change()
        sink.finish()
        var count = 0
        for await _ in changes {
            count += 1
        }
        return count > 0
    }
}
