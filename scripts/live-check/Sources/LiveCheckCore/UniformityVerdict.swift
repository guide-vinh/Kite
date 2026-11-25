import Foundation

/// What `PixelUniformity` found in a screenshot.
public enum UniformityVerdict: Sendable, Equatable {
    case hasContent
    /// Empty or fully transparent.
    case blank
    /// One flat colour.
    case uniform
}
