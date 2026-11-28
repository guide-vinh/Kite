import AppKit

/// Finds a SwiftUI element in a hosted window's real accessibility tree, as an assistive app does: a depth-first walk
/// of views (subviews and accessibility children) and SwiftUI elements (their children). Reads each element's own
/// label and value, and its custom action names, by key (`AccessibilityNodeInfo`'s caveat).
@MainActor
enum AccessibilityElementFinder {
    /// The first element whose own label is `label` and that has a frame, once the tree has it.
    static func element(labelled label: String, in window: NSWindow) async -> NSObject? {
        await element(in: window) { Self.label(of: $0) == label }
    }

    /// The first element that reads `text`, as its label or, for a static text, as its value.
    static func element(showing text: String, in window: NSWindow) async -> NSObject? {
        await element(in: window) { Self.label(of: $0) == text || Self.value(of: $0) == text }
    }

    static func label(of node: NSObject) -> String? {
        read("accessibilityLabel", of: node) as? String
    }

    static func value(of node: NSObject) -> String? {
        read("accessibilityValue", of: node) as? String
    }

    /// The names of the element's custom actions (VoiceOver's Actions rotor).
    static func customActionNames(of node: NSObject) -> [String] {
        let actions = read("accessibilityCustomActions", of: node) as? [NSAccessibilityCustomAction]
        return actions?.map(\.name) ?? []
    }

    private static func element(in window: NSWindow, where matches: (NSObject) -> Bool) async -> NSObject? {
        LayoutElementCollector.enableAccessibility()
        var found: NSObject?
        _ = await Poll.until {
            var visited: Set<ObjectIdentifier> = []
            found = window.contentView.flatMap { find(matches, in: $0, visited: &visited) }
            return found != nil
        }
        return found
    }

    private static func read(_ key: String, of node: NSObject) -> Any? {
        node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
    }

    private static func find(
        _ matches: (NSObject) -> Bool, in object: NSObject, visited: inout Set<ObjectIdentifier>
    ) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return nil
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if matches(object), info.screenFrame.width > 0 {
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(matches, in: child, visited: &visited) {
                return hit
            }
        }
        return nil
    }
}
