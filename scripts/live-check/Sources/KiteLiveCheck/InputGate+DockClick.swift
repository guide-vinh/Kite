import CoreGraphics
import Foundation
import LiveCheckCore

/// DOCKREOPEN: a real-pointer click on an item of the Dock. The one click sent while the copy is not the frontmost app:
/// a Dock click is how a person comes back to it. GitHub-hosted runner only, so no person's Dock is ever clicked.
extension InputGate {
    static var isHostedRunner: Bool {
        ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted"
    }

    func dockClick(at point: CGPoint) async throws {
        guard Self.isHostedRunner, mode == .classic else {
            throw InputGateError.needsIdle("a click on the Dock: hosted only")
        }
        try postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            try postDragPointer(type, at: point, from: point)
            try await Waiter.pause(Timing.dragEventGap)
        }
    }
}
