import ApplicationServices
import CoreGraphics
import Foundation
import UX1CheckCore

/// A snapshot of an AX subtree: value nodes for the pure finders, and the live elements at the same indices.
struct AXSnapshot {
    let nodes: [AXNode]
    let elements: [AXUIElement]

    func frame(_ index: Int?) -> CGRect? {
        index.flatMap { nodes[$0].frame }
    }
}

/// Reads the copy's AX tree (no input: reading is allowed, docs/slp/README.md "Live checks" 5). Addressed by PID.
@MainActor
struct AXReader {
    let app: AXUIElement

    init(pid: Int32) {
        app = AXUIElementCreateApplication(pid)
    }

    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        guard let value = attribute(element, name) else { return nil }
        if let text = value as? String {
            return text
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    static func element(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
    }

    static func frame(_ element: AXUIElement) -> CGRect? {
        guard let position = attribute(element, kAXPositionAttribute), let size = attribute(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &point)
        AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &extent)
        return CGRect(origin: point, size: extent)
    }

    /// The attributes of a node, fetched in ONE call (`AXUIElementCopyMultipleAttributeValues`): a full window walk
    /// is thousands of elements, and timed probes must stay cheap.
    static let nodeAttributes = [kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXDescriptionAttribute,
                                 kAXValueAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXSelectedAttribute,
                                 kAXEnabledAttribute, kAXChildrenAttribute, kAXHelpAttribute] as CFArray

    static func fetch(_ element: AXUIElement) -> [CFTypeRef?] {
        var values: CFArray?
        let status = AXUIElementCopyMultipleAttributeValues(
            element,
            nodeAttributes,
            AXCopyMultipleAttributeOptions(),
            &values
        )
        guard status == .success, let array = values as? [AnyObject] else {
            return Array(repeating: nil, count: CFArrayGetCount(nodeAttributes))
        }
        // A missing attribute comes back as an AXValue of type kAXValueAXErrorType: treat it as absent.
        return array.map { value -> CFTypeRef? in
            if CFGetTypeID(value) == AXValueGetTypeID(),
               AXValueGetType(unsafeDowncast(value, to: AXValue.self)) == .axError
            {
                return nil
            }
            return value
        }
    }

    static func text(_ value: CFTypeRef?) -> String? {
        if let text = value as? String {
            return text
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    static func axValue(_ value: CFTypeRef?) -> AXValue? {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXValue.self)
    }

    static func point(_ value: CFTypeRef?) -> CGPoint? {
        var result = CGPoint.zero
        guard let ax = axValue(value), AXValueGetValue(ax, .cgPoint, &result) else { return nil }
        return result
    }

    static func size(_ value: CFTypeRef?) -> CGSize? {
        var result = CGSize.zero
        guard let ax = axValue(value), AXValueGetValue(ax, .cgSize, &result) else { return nil }
        return result
    }

    static func node(_ values: [CFTypeRef?], depth: Int, parent: Int?) -> AXNode {
        let origin = point(values[5])
        let extent = size(values[6])
        let frame = origin.flatMap { corner in extent.map { CGRect(origin: corner, size: $0) } }
        return AXNode(
            role: text(values[0]) ?? "?", subrole: text(values[1]), title: text(values[2]),
            description: text(values[3]),
            value: text(values[4]), frame: frame, selected: (values[7] as? NSNumber)?.boolValue,
            enabled: (values[8] as? NSNumber)?.boolValue, help: text(values[10]), depth: depth, parent: parent
        )
    }

    static func node(_ element: AXUIElement, depth: Int, parent: Int?) -> AXNode {
        node(fetch(element), depth: depth, parent: parent)
    }

    /// Depth-first walk, bounded (`Limits.axMaxDepth`, `Limits.axMaxNodes`).
    static func snapshot(of root: AXUIElement) -> AXSnapshot {
        var nodes: [AXNode] = []
        var elements: [AXUIElement] = []
        var stack: [(AXUIElement, Int, Int?)] = [(root, 0, nil)]
        while let (element, depth, parent) = stack.popLast(), nodes.count < Limits.axMaxNodes {
            let index = nodes.count
            let values = fetch(element)
            nodes.append(node(values, depth: depth, parent: parent))
            elements.append(element)
            guard depth < Limits.axMaxDepth else { continue }
            let children = (values[9] as? [AXUIElement]) ?? []
            for child in children.reversed() {
                stack.append((child, depth + 1, index))
            }
        }
        return AXSnapshot(nodes: nodes, elements: elements)
    }

    var windows: [AXUIElement] {
        (Self.attribute(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
    }

    var mainWindow: AXUIElement? {
        Self.element(Self.attribute(app, kAXMainWindowAttribute))
    }

    var mainTitle: String {
        mainWindow.flatMap { Self.string($0, kAXTitleAttribute) } ?? ""
    }

    /// The main window's subtree (the window the checks work in).
    func snapshot() -> AXSnapshot {
        guard let window = mainWindow else { return AXSnapshot(nodes: [], elements: []) }
        return Self.snapshot(of: window)
    }

    func focusedNode() -> AXNode? {
        Self.element(Self.attribute(app, kAXFocusedUIElementAttribute)).map { Self.node($0, depth: 0, parent: nil) }
    }

    /// The focused element's selected text and selected range (as AX describes it), for "selected / caret moved".
    func focusedSelection() -> (text: String?, range: String?) {
        guard let element = Self.element(Self.attribute(app, kAXFocusedUIElementAttribute)) else { return (nil, nil) }
        let range = Self.attribute(element, kAXSelectedTextRangeAttribute).map { String(describing: $0) }
        return (Self.string(element, kAXSelectedTextAttribute), range)
    }

    func focusOwner() -> FocusOwner {
        FocusClassifier.classify(focusedNode())
    }

    func press(_ element: AXUIElement) -> Bool {
        AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    }

    func setSize(_ window: AXUIElement, _ size: CGSize) -> Bool {
        var extent = size
        guard let value = AXValueCreate(.cgSize, &extent) else { return false }
        return AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) == .success
    }

    func windowFrame(titled fragment: String) -> CGRect? {
        windows.first { (Self.string($0, kAXTitleAttribute) ?? "").contains(fragment) }.flatMap(Self.frame)
    }

    /// AX dump of the main window for the evidence folder (labels, frames, short values).
    func dump() -> String {
        snapshot().nodes.map(\.dumpLine).joined(separator: "\n") + "\n"
    }
}
