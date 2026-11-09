import AppKit
import CoreKit
import FileSystemKit
@testable import Kite
import SwiftUI
import Testing

/// A list card of Quick Open's family in the real project window (`ToolWindowsWindow`, fakes only) resized to the
/// minimum window of a text size, with eight open tabs, so every card has more rows than the window leaves room for:
/// Search Everywhere's All tab with "s" typed (`se`: files from the fake index, settings, the Find in Files row), its
/// Files tab, which is Go to File, listing the open tabs (`quickopen`), and Recent Files (`recentfiles`). Frames are
/// in window coordinates.
@MainActor
struct PopupCardWindow {
    enum Card: String, CaseIterable {
        case se, quickopen, recentfiles
    }

    static let files = (1 ... 8).map {
        SnapshotProject.root.appending(path: "Sources/Sample\($0).swift", directoryHint: .notDirectory)
    }

    let tool: ToolWindowsWindow
    let card: Card
    let textSize: UITextSize

    var window: NSWindow {
        tool.window
    }

    var workspace: WorkspaceViewModel {
        tool.workspace
    }

    static func make(
        _ card: Card, textSize: UITextSize, appearance: NSAppearance.Name = .darkAqua
    ) async throws -> PopupCardWindow {
        let scale = textSize.scale
        let tool = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, appearance: appearance,
            // At this size from the start: a resize after the tabs opened raced the tab strip's scroll to the active
            // tab, which then landed in one of two places (brief 30 fix round 2, cause G).
            windowSize: NSSize(
                width: scale.length(Layout.windowMinWidth),
                height: scale.length(Layout.windowMinHeight)
            ),
            sessions: [], files: files,
            wrap: { AnyView($0.environment(\.uiScale, scale)) }
        )
        switch card {
        case .se:
            await tool.project.fixture.fileIndex.setResults(files.compactMap { file in
                // The real matcher, so the highlights in the renders are the ones a user sees (step 37 item 5).
                FuzzyMatcher(query: Self.query).match(FuzzyCandidate(entry: IndexedEntry(
                    relativePath: "Sources/\(file.lastPathComponent)", isDirectory: false
                )))
            }, for: Self.query)
            #expect(await Poll.until { tool.workspace.fileIndex.isReady })
            tool.workspace.showSearchEverywhere(.all)
            tool.workspace.searchEverywhere.query = Self.query
            await tool.workspace.quickOpen.searchTask?.value
        case .quickopen:
            tool.workspace.showSearchEverywhere(.files)
        case .recentfiles:
            tool.workspace.showRecentFiles()
        }
        return PopupCardWindow(tool: tool, card: card, textSize: textSize)
    }

    /// Typed in the All tab: matches the fake index's files and several settings.
    private static let query = "s"

    /// The card's field, once it is in the window.
    func field() async -> FocusOnAppearTextField? {
        var found: FocusOnAppearTextField?
        _ = await Poll.until {
            let fields: [FocusOnAppearTextField] = window.contentView.map { Self.views(in: $0) } ?? []
            found = fields.first
            return found != nil
        }
        return found
    }

    /// The card's list under `field`: the SwiftUI scroll view (not the editor's text view's, not the tree's table's)
    /// below the field and over its columns, the nearest one when several; once it is in the window.
    func list(under field: NSView) async -> NSScrollView? {
        var found: NSScrollView?
        _ = await Poll.until {
            found = window.contentView.flatMap { Self.list(in: $0, under: field) }
            return found != nil
        }
        return found
    }

    func close() async {
        await tool.close()
    }

    private static func list(in root: NSView, under field: NSView) -> NSScrollView? {
        let fieldFrame = field.convert(field.bounds, to: nil)
        let candidates = views(in: root).filter { (scroll: NSScrollView) in
            guard !scroll.isHiddenOrHasHiddenAncestor, !(scroll.documentView is NSTextView),
                  !(scroll.documentView is NSTableView)
            else {
                return false
            }
            let frame = scroll.convert(scroll.bounds, to: nil)
            return frame.maxY <= fieldFrame.minY + 1 && frame.minX <= fieldFrame.midX && frame.maxX >= fieldFrame.midX
        }
        return candidates.max { $0.convert($0.bounds, to: nil).maxY < $1.convert($1.bounds, to: nil).maxY }
    }

    /// Every view of type `V` under `root`, depth first.
    private static func views<V: NSView>(in root: NSView) -> [V] {
        var found: [V] = []
        if let view = root as? V {
            found.append(view)
        }
        for subview in root.subviews {
            found += views(in: subview)
        }
        return found
    }
}
