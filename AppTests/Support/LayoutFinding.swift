import Foundation

/// One layout defect the audit found in a hosted window: which check, which element, and the numbers behind it.
struct LayoutFinding: Equatable, Sendable, CustomStringConvertible {
    enum Kind: String, Equatable, Sendable {
        /// Text that needs more room than its frame gives it.
        case truncated
        /// Two sibling controls (or two sibling texts) drawn over each other.
        case overlap
        /// An element outside the window's content or outside its parent.
        case outside
        /// Text whose contrast with its background is below WCAG AA.
        case contrast
    }

    let kind: Kind
    /// The element's accessibility role (`AXStaticText`, `AXButton`, …).
    let role: String
    /// The element's text.
    let label: String
    /// The element's readable path (`LayoutElement.path`).
    let path: String
    /// The measured number (needed width, overlap, distance outside, contrast ratio).
    let measured: Double
    /// The number it is held against (frame width, tolerance, minimum ratio).
    let limit: Double
    /// The numbers in words, e.g. `needs 212 pt, has 180 pt`.
    let detail: String

    var description: String {
        "\(kind.rawValue): \(role) \"\(label)\" (\(path)) \(detail)"
    }
}
