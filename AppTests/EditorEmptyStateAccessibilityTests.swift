import AppKit
@testable import Kite
import SwiftUI
import Testing

/// AUDITBASIC 6: with no file open, the editor's empty state exposed its decorative glyph to accessibility as an image
/// named after the symbol ("Plain Text Document"). An assistive app should read only the title, the sentence and the
/// hints. The walk goes through accessibility children only, as an assistive app's does.
@MainActor
@Suite(.serialized)
struct EditorEmptyStateAccessibilityTests {
    /// The real project window with no file open (`EmptyStateWindow`): the empty state sits under the workspace's
    /// `accessibilityHidden(hidesEditorEmptyState)`, which must not undo the glyph's own hiding.
    @Test func theGlyphIsNotExposed() async throws {
        LayoutElementCollector.enableAccessibility()
        let hosted = try await EmptyStateWindow.make(textSize: .medium, appearance: .aqua) { _ in
            SnapshotRenderer.windowSize
        }
        try await hosted.settle()
        let title = String(localized: "editor.empty.title", table: "Editor")
        var nodes: [NSObject] = []
        #expect(await Poll.until {
            nodes = exposedNodes(in: hosted.window)
            return nodes.contains { AccessibilityNodeInfo(node: $0).label == title }
        }, "the title is exposed")
        // SwiftUI names a symbol image's element after the symbol ("doc.text"), as the live AX dump showed.
        let glyphs = nodes.filter {
            AccessibilityNodeInfo(node: $0).role == NSAccessibility.Role.image.rawValue
                && identifier(of: $0) == SymbolName.editorEmpty
        }
        #expect(glyphs.isEmpty, "the glyph is exposed \(glyphs.count) time(s)")
        await hosted.close()
    }

    private func identifier(of node: NSObject) -> String? {
        let key = "accessibilityIdentifier"
        return node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) as? String : nil
    }

    private func exposedNodes(in window: NSWindow) -> [NSObject] {
        var found: [NSObject] = []
        var visited: Set<ObjectIdentifier> = []
        var pending = (window.accessibilityChildren() ?? []).compactMap { $0 as? NSObject }
        while !pending.isEmpty {
            let object = pending.removeFirst()
            guard visited.insert(ObjectIdentifier(object)).inserted else {
                continue
            }
            if let view = object as? NSView {
                pending += (view.accessibilityChildren() ?? []).compactMap { $0 as? NSObject }
                continue
            }
            found.append(object)
            pending += AccessibilityNodeInfo(node: object).children.compactMap { $0 as? NSObject }
        }
        return found
    }
}
