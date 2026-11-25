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
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(raw, name as CFString, &value) == .success else { return nil }
        return value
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
        guard let value = attribute(name), CFGetTypeID(value) == CFArrayGetTypeID(),
              let array = value as? [AnyObject]
        else { return [] }
        return array.compactMap { item in
            guard CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
            return AXElement(raw: unsafeDowncast(item, to: AXUIElement.self))
        }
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
