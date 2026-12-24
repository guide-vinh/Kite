import ApplicationServices
import Foundation

/// Read-only view of one Accessibility element of the copy. Reading is always allowed; every action or value change
/// goes through `InputGate`.
@MainActor
struct AXElement {
    let raw: AXUIElement

    /// The copy's application element, addressed by PID only.
    static func application(pid: pid_t) -> AXElement {
        AXElement(raw: AXUIElementCreateApplication(pid))
    }

    func attribute(_ name: String) -> CFTypeRef? {
        read(name).value
    }

    /// The value with the read's `AXError` kept (LC8): `nil` with `.success` is not the same as no answer.
    func read(_ name: String) -> (value: CFTypeRef?, error: AXError) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(raw, name as CFString, &value)
        return (error == .success ? value : nil, error)
    }

    func string(_ name: String) -> String? {
        attribute(name) as? String
    }

    func bool(_ name: String) -> Bool? {
        attribute(name) as? Bool
    }

    func element(_ name: String) -> AXElement? {
        guard let value = attribute(name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return AXElement(raw: unsafeDowncast(value, to: AXUIElement.self))
    }

    func elements(_ name: String) -> [AXElement] {
        elementsReading(name).elements
    }

    /// The elements of an array attribute and the read's `AXError`.
    func elementsReading(_ name: String) -> (elements: [AXElement], error: AXError) {
        let (value, error) = read(name)
        guard let value, CFGetTypeID(value) == CFArrayGetTypeID(), let array = value as? [AnyObject] else {
            return ([], error)
        }
        let elements = array.compactMap { item -> AXElement? in
            guard CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
            return AXElement(raw: unsafeDowncast(item, to: AXUIElement.self))
        }
        return (elements, error)
    }

    /// The number of elements of an array attribute, without the elements; 0 when there is no such array.
    func count(_ name: String) -> Int {
        var count: CFIndex = 0
        return AXUIElementGetAttributeValueCount(raw, name as CFString, &count) == .success ? count : 0
    }

    var role: String? {
        string(kAXRoleAttribute)
    }

    var subrole: String? {
        string(kAXSubroleAttribute)
    }

    var title: String? {
        string(kAXTitleAttribute)
    }

    var label: String? {
        string(kAXDescriptionAttribute)
    }

    var identifier: String? {
        string(kAXIdentifierAttribute)
    }

    var help: String? {
        string(kAXHelpAttribute)
    }

    var children: [AXElement] {
        elements(kAXChildrenAttribute)
    }

    /// The children and the read's `AXError` (LC8: dumps name an error, so empty and no answer differ).
    var childrenReading: (elements: [AXElement], error: AXError) {
        elementsReading(kAXChildrenAttribute)
    }

    var windows: [AXElement] {
        elements(kAXWindowsAttribute)
    }

    var menuBar: AXElement? {
        element(kAXMenuBarAttribute)
    }

    var focusedElement: AXElement? {
        element(kAXFocusedUIElementAttribute)
    }

    var isEnabled: Bool? {
        bool(kAXEnabledAttribute)
    }

    /// The value as text: strings as they are, numbers and booleans described.
    var valueText: String? {
        guard let value = attribute(kAXValueAttribute) else { return nil }
        if let text = value as? String {
            return text
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    var actionNames: [String] {
        var names: CFArray?
        guard AXUIElementCopyActionNames(raw, &names) == .success, let list = names as? [String] else { return [] }
        return list
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(raw, &pid) == .success ? pid : nil
    }
}
