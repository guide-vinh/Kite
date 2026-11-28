import Foundation

/// Readable names of the Accessibility API's `AXError` raw values (LC8): a dump or an outline names the error of a
/// read that did not succeed, so an element whose children are empty and one that gave no answer (a timeout, a dead
/// element) differ in the evidence.
public enum AXErrorText {
    public static let success: Int32 = 0
    /// `kAXErrorAttributeUnsupported` and `kAXErrorNoValue`: the element has no such attribute; for `AXChildren`
    /// the normal answer of a leaf, so no note.
    public static let noChildrenAnswers: Set<Int32> = [-25205, -25212]

    private static let names: [Int32: String] = [
        -25200: "failure", -25201: "illegalArgument", -25202: "invalidUIElement",
        -25203: "invalidUIElementObserver", -25204: "cannotComplete", -25205: "attributeUnsupported",
        -25206: "actionUnsupported", -25207: "notificationUnsupported", -25208: "notImplemented",
        -25209: "notificationAlreadyRegistered", -25210: "notificationNotRegistered", -25211: "apiDisabled",
        -25212: "noValue", -25213: "parameterizedAttributeUnsupported", -25214: "notEnoughPrecision",
    ]

    /// `"cannotComplete (-25204)"`; `"success"` for 0, `"AXError -1"` for a code the API does not name.
    public static func name(_ code: Int32) -> String {
        guard code != success else { return "success" }
        guard let name = names[code] else { return "AXError \(code)" }
        return "\(name) (\(code))"
    }

    /// The note a dump line carries for an `AXChildren` read: `nil` when it succeeded or the element has none.
    public static func childrenNote(code: Int32) -> String? {
        guard code != success, !noChildrenAnswers.contains(code) else { return nil }
        return "children=\(name(code))"
    }
}
