import AppKit

/// Every SwiftUI accessibility element under a window's content view, with the object that answers for it (so a test
/// can send it the accessibility press).
@MainActor
enum AccessibilityNodeWalker {
    static func nodes(in window: NSWindow) -> [AccessibilityNodeInfo] {
        elements(in: window).map(\.info)
    }

    static func elements(in window: NSWindow) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
        window.contentView.map { elements(under: $0) } ?? []
    }

    /// The list row whose accessibility elements name `name` first (a Changes row's label starts with its file
    /// name); section header rows are rows too, so tests find rows by name, not by a fixed index.
    static func row(named name: String, in table: NSTableView) -> Int? {
        (0 ..< table.numberOfRows).first { row in
            guard let view = table.view(atColumn: 0, row: row, makeIfNecessary: true) else { return false }
            return elements(under: view).contains { $0.info.label.hasPrefix(name) }
        }
    }

    static func elements(under root: NSView) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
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
        walk(root)
        return result
    }
}
