import CoreGraphics

/// Reports the fade's height to a test.
@MainActor
final class CommitOutputFadeProbe {
    private(set) var height: CGFloat = 0

    func placed(height: CGFloat) {
        self.height = height
    }
}
