import AppKit

/// Every SwiftUI accessibility element under a window's content view, with the object that answers for it (so a test
/// can send it the accessibility press).
@MainActor
enum AccessibilityNodeWalker {
    static func nodes(in window: NSWindow) -> [AccessibilityNodeInfo] {
        elements(in: window).map(\.info)
    }

    static func elements(in window: NSWindow) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
        var result: [(object: NSObject, info: AccessibilityNodeInfo)] = []
        var visited: Set<ObjectIdentifier> = []
        func walk(_ object: NSObject) {
            guard visited.insert(ObjectIdentifier(object)).inserted else { return }
            let children: [Any]
            if let view = object as? NSView {
                children = (view.accessibilityChildren() ?? []) + view.subviews
            } else {
                let info = AccessibilityNodeInfo(node: object)
                result.append((object, info))
                children = info.children
            }
            for case let child as NSObject in children {
                walk(child)
            }
        }
        if let content = window.contentView {
            walk(content)
        }
        return result
    }
}
