import AppKit

/// `SheetAccessibilityButtons`' view: once in a window, and again when accessibility turns on, it looks for the two
/// buttons in the window's accessibility tree (views' accessibility children and SwiftUI's elements, as an assistive
/// app walks it), retrying while the tree is not built yet, and sets the window's `accessibilityDefaultButton` and
/// `accessibilityCancelButton`. Not an accessibility element itself; draws nothing and takes no clicks.
final class SheetAccessibilityButtonsView: NSView {
    private var defaultID: String
    private var cancelID: String
    private var isAccessibilityEnabled = false
    private var lookup: Task<Void, Never>?

    init(defaultID: String, cancelID: String) {
        self.defaultID = defaultID
        self.cancelID = cancelID
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            lookup?.cancel()
        } else {
            startLookup()
        }
    }

    func update(defaultID: String, cancelID: String, isAccessibilityEnabled: Bool) {
        let changed = defaultID != self.defaultID || cancelID != self.cancelID
            || isAccessibilityEnabled != self.isAccessibilityEnabled
        self.defaultID = defaultID
        self.cancelID = cancelID
        self.isAccessibilityEnabled = isAccessibilityEnabled
        if changed, window != nil {
            startLookup()
        }
    }

    private func startLookup() {
        lookup?.cancel()
        lookup = Task { @MainActor [weak self] in
            for _ in 0 ..< Limits.sheetAccessibilityButtonsAttempts {
                guard let self, !Task.isCancelled else {
                    return
                }
                if applyButtons() {
                    return
                }
                // Cancelled (the view left its window): the loop's guard ends it.
                try? await Task.sleep(for: Timing.sheetAccessibilityButtonsRetry)
            }
        }
    }

    /// Sets the window's two buttons when both are in its tree; whether they were.
    private func applyButtons() -> Bool {
        guard let window, let root = window.contentView else {
            return false
        }
        let found = elements(withIDs: [defaultID, cancelID], under: root)
        guard let defaultButton = found[defaultID], let cancelButton = found[cancelID] else {
            return false
        }
        window.setAccessibilityDefaultButton(defaultButton)
        window.setAccessibilityCancelButton(cancelButton)
        return true
    }

    /// The elements under `root` whose accessibility identifier is one of `ids`, by identifier.
    private func elements(withIDs ids: Set<String>, under root: NSView) -> [String: NSObject] {
        var found: [String: NSObject] = [:]
        var visited: Set<ObjectIdentifier> = []
        var pending: [NSObject] = [root]
        while let object = pending.popLast(), found.count < ids.count,
              visited.count < Limits.sheetAccessibilityButtonsVisitedElements
        {
            guard visited.insert(ObjectIdentifier(object)).inserted else {
                continue
            }
            if let id = Self.identifier(of: object), ids.contains(id), found[id] == nil {
                found[id] = object
            }
            pending += Self.children(of: object)
        }
        return found
    }

    /// SwiftUI's elements answer the `NSAccessibility` getters without conforming to the protocol in Swift's view, so
    /// they are read by key after checking the element has it (a missing key would raise).
    private static func identifier(of object: NSObject) -> String? {
        if let view = object as? NSView {
            return view.accessibilityIdentifier()
        }
        return read("accessibilityIdentifier", of: object) as? String
    }

    private static func children(of object: NSObject) -> [NSObject] {
        if let view = object as? NSView {
            return ((view.accessibilityChildren() ?? []) + view.subviews).compactMap { $0 as? NSObject }
        }
        return ((read("accessibilityChildren", of: object) as? [Any]) ?? []).compactMap { $0 as? NSObject }
    }

    private static func read(_ key: String, of object: NSObject) -> Any? {
        object.responds(to: NSSelectorFromString(key)) ? object.value(forKey: key) : nil
    }
}
