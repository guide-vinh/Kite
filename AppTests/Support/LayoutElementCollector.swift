import AppKit
@testable import TerminalKit

/// The layout elements of a hosted window: every visible view of its content view's AppKit tree, and the SwiftUI
/// elements of each view's accessibility children (`NSHostingView`, SwiftUI's scroll views). The insides of documents
/// (`NSTextView`, the terminal's `TerminalGridView`) and scroll bars are not walked: they are content, not layout.
///
/// SwiftUI builds its accessibility tree only once an accessibility client asks for it. `enableAccessibility()` sets
/// the in-process `AXEnhancedUserInterface` attribute assistive apps set; from then on every hosting view's elements
/// carry real frames at once, without a layout pass or a delay (RV1-P1 Step 0: 0 elements before, 59 after for the
/// Settings window; the pixels of a window drawn before and after are identical).
@MainActor
struct LayoutElementCollector {
    /// Where a walk stands: the element above, its path components, its depth, and whether something above scrolls.
    private struct Context {
        let parentID: Int?
        let path: [String]
        let depth: Int
        let isInScrollingAncestor: Bool
        /// What the scrolling ancestors show (window coordinates), `nil` when none scrolls.
        var visibleRect: CGRect?
        /// The view that draws the elements found here: the view itself, or the hosting view of SwiftUI elements.
        var owner: NSView?

        /// `visibleRect` narrowed to `rect`, the visible part of a scrolling element.
        func clipped(to rect: CGRect) -> CGRect {
            visibleRect.map { $0.intersection(rect) } ?? rect
        }
    }

    /// The window's elements, parents before children.
    private(set) var elements: [LayoutElement] = []
    /// The walk stopped at `LayoutAuditLimits.maximumElements` or `maximumDepth`.
    private(set) var reachedLimit = false
    /// The view that draws each element (by id): an AppKit element's own view, a SwiftUI element's hosting view.
    private(set) var owners: [Int: NSView] = [:]

    private let window: NSWindow
    /// Views and SwiftUI elements already collected: SwiftUI lists the same elements as accessibility children of
    /// several nested views (its scroll view, clip view, document view and group container).
    private var visited: Set<ObjectIdentifier> = []

    /// The attribute assistive apps set on an application to ask for its full accessibility tree.
    private static let enhancedUserInterfaceAttribute = "AXEnhancedUserInterface"
    /// The informal-protocol setter (the typed one is deprecated, and a deprecation warning fails the build).
    private static let setValueSelector = "accessibilitySetValue:forAttribute:"
    /// The bundle of SwiftUI's accessibility elements.
    private static let swiftUIBundleIdentifier = "com.apple.SwiftUI"
    /// Path components kept in an element's readable path (the root and the last ones).
    private static let pathComponents = 5

    /// The elements of `window`, whether the walk reached a limit, and the view that draws each element.
    static func collect(in window: NSWindow) -> (elements: [LayoutElement], reachedLimit: Bool, owners: [Int: NSView]) {
        enableAccessibility()
        window.layoutIfNeeded()
        var collector = LayoutElementCollector(window: window)
        if let content = window.contentView {
            let root = Context(
                parentID: nil, path: [], depth: 0, isInScrollingAncestor: false, visibleRect: nil, owner: content
            )
            collector.visit(view: content, context: root)
        }
        return (collector.elements, collector.reachedLimit, collector.owners)
    }

    /// Asks SwiftUI to build its accessibility trees (see the type's comment). Idempotent.
    static func enableAccessibility() {
        let selector = NSSelectorFromString(setValueSelector)
        let application = NSApplication.shared
        guard application.responds(to: selector) else {
            return
        }
        _ = application.perform(selector, with: NSNumber(value: true), with: enhancedUserInterfaceAttribute)
    }

    // MARK: AppKit views

    private mutating func visit(view: NSView, context: Context) {
        guard !view.isHidden, view.alphaValue > 0, admits(depth: context.depth),
              visited.insert(ObjectIdentifier(view)).inserted
        else {
            return
        }
        let path = context.path + [Self.component(of: view)]
        let text = AppKitTextInfo(view: view)
        let id = add(
            source: .appKit, role: AppKitRole.role(of: view), label: text.label,
            frame: windowFrame(ofWindowRect: view.convert(view.bounds, to: nil)), isEnabled: text.isEnabled,
            context: context, path: path, text: text
        )
        owners[id] = view
        guard !Self.isLeaf(view) else {
            return
        }
        let scrolls = view is NSScrollView || view is NSClipView
        let inner = Context(
            parentID: id, path: path, depth: context.depth + 1,
            isInScrollingAncestor: context.isInScrollingAncestor || scrolls,
            visibleRect: scrolls ? context.clipped(to: visibleRect(of: view)) : context.visibleRect, owner: view
        )
        for child in view.accessibilityChildren() ?? [] {
            if let node = child as? NSObject, Self.isSwiftUINode(node) {
                visit(node: node, context: inner)
            }
        }
        for subview in view.subviews {
            visit(view: subview, context: inner)
        }
    }

    /// Views whose insides are not layout: documents, scroll bars, and a control's own parts (an `NSButton`'s
    /// bezel and title views share its frame).
    private static func isLeaf(_ view: NSView) -> Bool {
        view is NSTextView || view is TerminalGridView || view is NSScroller || view is NSControl
    }

    // MARK: SwiftUI accessibility elements

    private mutating func visit(node: NSObject, context: Context) {
        guard admits(depth: context.depth), visited.insert(ObjectIdentifier(node)).inserted else {
            return
        }
        let info = AccessibilityNodeInfo(node: node)
        let role = info.role ?? AppKitRole.unknown
        let path = context.path + [role]
        let frame = windowFrame(ofScreenRect: info.screenFrame)
        let id = add(
            source: .swiftUI, role: role, label: info.label, frame: frame, isEnabled: info.isEnabled,
            context: context, path: path, text: nil
        )
        owners[id] = context.owner
        let scrolls = role == NSAccessibility.Role.scrollArea.rawValue
        let inner = Context(
            parentID: id, path: path, depth: context.depth + 1,
            isInScrollingAncestor: context.isInScrollingAncestor || scrolls,
            visibleRect: scrolls && !frame.isEmpty ? context.clipped(to: frame) : context.visibleRect,
            owner: context.owner
        )
        // A child that is a view is a subview of the hosting view too; the view walk reaches it.
        for child in info.children {
            if let child = child as? NSObject, Self.isSwiftUINode(child) {
                visit(node: child, context: inner)
            }
        }
    }

    /// A SwiftUI accessibility element: not a view (the view walk covers those), not a cell (its control view stands
    /// for it), and from SwiftUI (AppKit's own parts, such as a stepper's arrows, are not layout).
    private static func isSwiftUINode(_ object: NSObject) -> Bool {
        !(object is NSView) && !(object is NSCell)
            && Bundle(for: type(of: object)).bundleIdentifier == swiftUIBundleIdentifier
    }

    // MARK: Shared

    /// `true` while the walk is within its limits; marks `reachedLimit` once it is not.
    private mutating func admits(depth: Int) -> Bool {
        let admitted = depth < LayoutAuditLimits.maximumDepth && elements.count < LayoutAuditLimits.maximumElements
        reachedLimit = reachedLimit || !admitted
        return admitted
    }

    private mutating func add(
        source: LayoutElement.Source, role: String, label: String, frame: CGRect, isEnabled: Bool,
        context: Context, path: [String], text: AppKitTextInfo?
    ) -> Int {
        let id = elements.count
        elements.append(LayoutElement(
            id: id, parentID: context.parentID, source: source, role: role, label: label, frame: frame,
            isEnabled: isEnabled, isInScrollingAncestor: context.isInScrollingAncestor,
            visibleRect: context.visibleRect, fontSize: text?.fontSize,
            fontWeight: text?.fontWeight, fittingSize: text?.fittingSize, path: Self.readable(path)
        ))
        return id
    }

    /// A rect in the window's base coordinates (origin bottom-left) as window coordinates (origin top-left).
    private func windowFrame(ofWindowRect rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: window.frame.height - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The part of a scroll view's document it shows: its clip view's bounds (a clip view: its own), in window
    /// coordinates.
    private func visibleRect(of view: NSView) -> CGRect {
        let clip = (view as? NSScrollView)?.contentView ?? view
        return windowFrame(ofWindowRect: clip.convert(clip.bounds, to: nil))
    }

    private func windowFrame(ofScreenRect rect: CGRect) -> CGRect {
        rect.isEmpty ? .zero : windowFrame(ofWindowRect: window.convertFromScreen(rect))
    }

    /// A view's class name without generic arguments; a hosting view is named by its root view
    /// (`NSHostingView<ModifiedContent<SettingsView, …>>` → `SettingsView`).
    private static func component(of view: NSView) -> String {
        let name = String(describing: type(of: view))
        let generic = "ModifiedContent<"
        guard let open = name.firstIndex(of: "<") else {
            return name
        }
        var inner = name[name.index(after: open)...]
        while inner.hasPrefix(generic) {
            inner = inner.dropFirst(generic.count)
        }
        let root = inner.prefix { $0 != "," && $0 != ">" && $0 != "<" }
        return root.isEmpty ? String(name[..<open]) : String(root)
    }

    private static func readable(_ path: [String]) -> String {
        guard path.count > pathComponents, let root = path.first else {
            return path.joined(separator: " > ")
        }
        return ([root, "…"] + path.suffix(pathComponents - 1)).joined(separator: " > ")
    }
}
