import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 30: the tab row animates the active tab, and that animation stopped the close button's AppKit content at a
/// fraction of a point, so the "×" was drawn off the pixel grid until the next change.
@MainActor
struct EditorTabCloseGeometryTests {
    private static let rounds = 6
    private static let pixelsPerPoint: CGFloat = 2
    private static let files = ["One.swift", "Two.swift", "Three.swift"].map {
        SnapshotProject.root.appending(path: $0, directoryHint: .notDirectory)
    }

    @Test func theCloseButtonsContentStaysOnThePixelGridAfterSwitchingTabs() async throws {
        for _ in 0 ..< Self.rounds {
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: SnapshotSessions.threeTabs()
            )
            let workspace = try #require(await project.open())
            let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
            for (index, file) in Self.files.enumerated() {
                let fingerprint = FakeTextFileService.fingerprint(Int64(index))
                project.fixture.textFiles.setText(EditorSnapshotSample.swiftSource, at: file, fingerprint: fingerprint)
                await workspace.editorTabs.open(file, mode: .permanent)
            }
            let tabs = workspace.editorTabs
            try await tabs.activate(#require(tabs.tabs.first).id)
            try await tabs.activate(#require(tabs.tabs.last).id)
            try await Task.sleep(for: SnapshotRenderer.settleTime) // Past the tab row's animation.
            let root = try #require(window.contentView)
            let offGrid = Self.offGridButtonContent(under: root)
            #expect(offGrid.isEmpty, "\(offGrid)")
            await project.close()
            window.close()
        }
    }

    /// Frames of views inside a button that do not sit on the pixel grid.
    private static func offGridButtonContent(under root: NSView, inButton: Bool = false) -> [NSRect] {
        var found: [NSRect] = []
        if inButton, (root.frame.minX * pixelsPerPoint).rounded() != root.frame.minX * pixelsPerPoint {
            found.append(root.frame)
        }
        for sub in root.subviews {
            found += offGridButtonContent(under: sub, inButton: inButton || root is NSButton)
        }
        return found
    }
}
