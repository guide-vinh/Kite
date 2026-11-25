import AppKit
import Foundation
@testable import Kite
import Testing

/// A sheet's parts found in its accessibility tree, as an assistive app finds them (G9, after `WorktreeSheetHost`'s
/// helpers): buttons by label, text by label or value, the accessibility press, a click point and a key-down.
@MainActor
struct SheetProbe {
    private static let buttonRole = NSAccessibility.Role.button.rawValue
    /// The press an assistive app sends (AXPress, VoiceOver's VO-Space), as SwiftUI's elements answer it.
    private static let pressSelector = "accessibilityPerformPress"

    /// The sheet's button labelled `label`, once the tree has it; `nil` when it is not exposed.
    func button(_ label: String, in sheet: NSWindow) async -> NSObject? {
        LayoutElementCollector.enableAccessibility()
        var found: NSObject?
        _ = await Poll.until {
            found = Self.first(in: sheet) { info in
                info.label == label && info.role == Self.buttonRole && info.screenFrame.width > 0
            }
            return found != nil
        }
        return found
    }

    /// Whether an element of the sheet shows `text` (its label, title or value), once the tree has it.
    func containsText(_ text: String, in sheet: NSWindow) async -> Bool {
        LayoutElementCollector.enableAccessibility()
        return await Poll.until { Self.first(in: sheet) { $0.label == text } != nil }
    }

    /// The window point at the centre of `node`'s accessibility frame (where a click on it lands).
    func centre(of node: NSObject, in sheet: NSWindow) -> NSPoint {
        let frame = AccessibilityNodeInfo(node: node).screenFrame
        return sheet.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
    }

    /// Sends `node` the accessibility press, as VoiceOver's VO-Space does.
    func pressAccessibly(_ node: NSObject) {
        let selector = NSSelectorFromString(Self.pressSelector)
        #expect(node.responds(to: selector), "the button answers the press")
        _ = node.perform(selector)
    }

    /// `shortcut`'s key-down through `NSApp.sendEvent` into `target`, then a settle.
    func press(_ shortcut: Shortcut, in target: NSWindow) async throws {
        let event = try RealKeyEvent.keyDown(for: shortcut)
        let routed = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: event.modifierFlags, timestamp: event.timestamp,
            windowNumber: target.windowNumber, context: nil, characters: event.characters ?? "",
            charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "", isARepeat: false,
            keyCode: event.keyCode
        ))
        NSApp.sendEvent(routed)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    private static func first(in sheet: NSWindow, where matches: (AccessibilityNodeInfo) -> Bool) -> NSObject? {
        var visited: Set<ObjectIdentifier> = []
        return sheet.contentView.flatMap { find(in: $0, visited: &visited, where: matches) }
    }

    /// A depth-first walk of views (subviews and accessibility children) and SwiftUI elements (their children).
    private static func find(
        in object: NSObject, visited: inout Set<ObjectIdentifier>, where matches: (AccessibilityNodeInfo) -> Bool
    ) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return nil
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if matches(info) {
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(in: child, visited: &visited, where: matches) {
                return hit
            }
        }
        return nil
    }
}
