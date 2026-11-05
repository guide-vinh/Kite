import Foundation

/// The cursor's shape and blink (DECSCUSR and DEC private mode 12), TE-SEQ-21.
public struct ScreenCursorStyle: Sendable, Equatable {
    public var shape: ScreenCursorShape
    public var blinking: Bool

    public init(shape: ScreenCursorShape, blinking: Bool) {
        self.shape = shape
        self.blinking = blinking
    }
}
