import AppKit

/// What a SwiftUI accessibility element (`AccessibilityNode`) reports. Those elements answer the `NSAccessibility`
/// getters but do not conform to the protocol in Swift's view, so each getter is read by key, after checking that
/// the element has it (reading a missing key would raise).
@MainActor
struct AccessibilityNodeInfo {
    let role: String?
    /// The label, else the title, else the string value (a static text's text is its value).
    let label: String
    /// Screen coordinates.
    let screenFrame: CGRect
    let isEnabled: Bool
    let children: [Any]

    init(node: NSObject) {
        func read(_ key: String) -> Any? {
            node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
        }
        role = read("accessibilityRole") as? String
        let texts = ["accessibilityLabel", "accessibilityTitle", "accessibilityValue"]
            .compactMap { read($0) as? String }
        label = texts.first { !$0.isEmpty } ?? ""
        screenFrame = (read("accessibilityFrame") as? NSValue)?.rectValue ?? .zero
        isEnabled = (read("isAccessibilityEnabled") as? Bool) ?? true
        children = (read("accessibilityChildren") as? [Any]) ?? []
    }
}
