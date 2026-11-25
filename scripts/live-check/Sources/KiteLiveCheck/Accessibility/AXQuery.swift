import Foundation

/// What to look for in the copy's Accessibility tree. Every given field must match exactly; `nil` fields are ignored.
/// `valueContains` matches a substring of the element's value.
struct AXQuery: Sendable, CustomStringConvertible {
    var role: String?
    var title: String?
    var label: String?
    var identifier: String?
    var value: String?
    var valueContains: String?

    init(
        role: String? = nil,
        title: String? = nil,
        label: String? = nil,
        identifier: String? = nil,
        value: String? = nil,
        valueContains: String? = nil
    ) {
        self.role = role
        self.title = title
        self.label = label
        self.identifier = identifier
        self.value = value
        self.valueContains = valueContains
    }

    @MainActor
    func matches(_ element: AXElement) -> Bool {
        if let role, element.role != role {
            return false
        }
        if let title, element.title != title {
            return false
        }
        if let label, element.label != label {
            return false
        }
        if let identifier, element.identifier != identifier {
            return false
        }
        if value != nil || valueContains != nil {
            let text = element.valueText
            if let value, text != value {
                return false
            }
            if let valueContains, !(text ?? "").contains(valueContains) {
                return false
            }
        }
        return true
    }

    var description: String {
        let parts: [(String, String?)] = [
            ("role", role), ("title", title), ("label", label), ("identifier", identifier), ("value", value),
            ("valueContains", valueContains),
        ]
        return parts.compactMap { name, value in value.map { "\(name)=\($0)" } }.joined(separator: " ")
    }
}
