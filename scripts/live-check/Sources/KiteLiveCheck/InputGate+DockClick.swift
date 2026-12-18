import CoreGraphics
import Foundation
import LiveCheckCore

/// DOCKREOPEN: a real-pointer click outside the focus guard: on the Dock or the menu bar (how a person comes back to an
/// app that is not in front or has no window), or on a window the caller found under the point. GitHub-hosted runner
/// only, so no person's Dock is ever clicked.
extension InputGate {
    static var isHostedRunner: Bool {
        ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted"
    }

    func hostedClick(at point: CGPoint) async throws {
        guard Self.isHostedRunner, mode == .classic else {
            throw InputGateError.needsIdle("a click with the copy not in front: hosted only")
        }
        try releaseModifiers([.command, .shift, .option, .control]) // A plain click: no key held from an earlier step.
        try postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            try postDragPointer(type, at: point, from: point)
            try await Waiter.pause(Timing.dragEventGap)
        }
    }
}
