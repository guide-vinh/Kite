import CoreGraphics
import Foundation

/// A project window's frame as it is remembered (`ProjectWindowRecord.frame`), in AppKit's global screen coordinates
/// (points, origin at the bottom left of the primary screen). Written when the window stops moving or resizing outside
/// full screen; put back when the window opens again (`placed(on:minimum:)`), so it always lands on a screen that is
/// still there.
struct WindowFrame: Codable, Sendable, Equatable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(_ rect: CGRect) {
        x = rect.minX
        y = rect.minY
        width = rect.width
        height = rect.height
    }

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    /// The frame to give the window now: on the screen (`visibleFrames`, each screen's area without the menu bar and
    /// the Dock) the remembered frame overlaps most, no smaller than `minimum`, no larger than that screen and moved
    /// wholly onto it. `nil` when the frame is empty or lies on no screen (a display that was unplugged): the window
    /// then keeps the place the system gives it.
    func placed(on visibleFrames: [CGRect], minimum: CGSize) -> CGRect? {
        let saved = rect
        guard saved.width > 0, saved.height > 0, saved.minX.isFinite, saved.minY.isFinite else {
            return nil
        }
        let overlaps = visibleFrames.map { screen in (screen, Self.area(screen.intersection(saved))) }
        guard let screen = overlaps.filter({ $0.1 > 0 }).max(by: { $0.1 < $1.1 })?.0 else {
            return nil
        }
        let width = min(max(saved.width, minimum.width), screen.width)
        let height = min(max(saved.height, minimum.height), screen.height)
        let originX = min(max(saved.minX, screen.minX), screen.maxX - width)
        let originY = min(max(saved.minY, screen.minY), screen.maxY - height)
        return CGRect(x: originX, y: originY, width: width, height: height)
    }

    private static func area(_ rect: CGRect) -> Double {
        rect.isNull ? 0 : rect.width * rect.height
    }
}
