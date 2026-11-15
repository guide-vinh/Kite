import CoreGraphics
import Foundation

/// A value snapshot of one AX element (global screen coordinates, top-left origin, as AX reports them).
public struct AXNode: Sendable, Equatable {
    public let role: String
    public let subrole: String?
    public let title: String?
    public let description: String?
    public let value: String?
    public let frame: CGRect?
    public let selected: Bool?
    public let enabled: Bool?
    /// AX help: the native tooltip text (`.help`, `toolTip`), nil when there is none.
    public let help: String?
    public let depth: Int
    /// Index of the parent in the snapshot array (nil for the root).
    public let parent: Int?

    public init(
        role: String, subrole: String? = nil, title: String? = nil, description: String? = nil, value: String? = nil,
        frame: CGRect? = nil, selected: Bool? = nil, enabled: Bool? = nil, help: String? = nil, depth: Int = 0,
        parent: Int? = nil
    ) {
        self.role = role
        self.subrole = subrole
        self.title = title
        self.description = description
        self.value = value
        self.frame = frame
        self.selected = selected
        self.enabled = enabled
        self.help = help
        self.depth = depth
        self.parent = parent
    }

    /// The label a person would hear: AX description first (SwiftUI `accessibilityLabel`), else the title.
    public var label: String {
        [description, title].compactMap(\.self).first { !$0.isEmpty } ?? ""
    }

    /// Label, else value: SwiftUI `Text` is an `AXStaticText` whose words are its value.
    public var words: String {
        label.isEmpty ? (value ?? "") : label
    }

    public var numericValue: Double? {
        value.flatMap(Double.init)
    }

    /// One line for the AX dump in the evidence folder (no file contents: values are cut to a short prefix).
    public var dumpLine: String {
        let indent = String(repeating: "  ", count: depth)
        let shortValue = value.map { String($0.prefix(Limits.dumpValuePrefix)) } ?? ""
        let rect = frame.map { String(format: "(%.0f,%.0f %.0fx%.0f)", $0.minX, $0.minY, $0.width, $0.height) } ?? ""
        let state = selected == true ? " [selected]" : ""
        return "\(indent)\(role)\(subrole.map { "/\($0)" } ?? "") \"\(label)\" \(rect)\(state) value=\"\(shortValue)\""
    }
}
