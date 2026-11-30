import CoreGraphics
import Foundation

/// A project's own app icon, found in its folder (`ProjectIconProviding`) and decoded small for the project rail's
/// avatar: its transparent margins trimmed, at most `ProjectIconLimits.pixelSize` on its longest side.
public struct ProjectIcon: Sendable, Equatable {
    public let image: CGImage
    /// The file the icon was decoded from (inside the project folder).
    public let source: URL

    public init(image: CGImage, source: URL) {
        self.image = image
        self.source = source
    }
}
