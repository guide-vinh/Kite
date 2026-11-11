import Foundation
import LiveCheckCore

/// Errors of the executable. `isAbort` errors end a run with exit 2 (safety refusal); the others are setup errors
/// (exit 3) unless they happen inside a check.
enum HarnessError: Error, LocalizedError {
    case toolMissing(String)
    case toolFailed(tool: String, status: Int32, output: String)
    case toolTimedOut(String)
    case mainCheckoutUnknown(String)
    case sourceAppInvalid(String)
    case existingCopyNotOurs(String)
    case copyVerificationFailed(String)
    case processConflicts([String])
    case fixtureFailed(String)
    case lockNotHeld(String)
    case launchFailed(String)
    case copyDied
    case safetyRefusal(String)
    case cleanupIncomplete([String])
    case selfTestFailed(String)
    case imageFailed(String)
    case quitFailed(String)
    case notAFixture(String)
    case exploreLockTaken(String)
    case exploreTookFocus(String)

    var errorDescription: String? {
        switch self {
        case let .toolMissing(name): "\(name) not found on PATH"
        case let .toolFailed(tool, status, output): "\(tool) exited \(status): \(output)"
        case let .toolTimedOut(tool): "\(tool) did not finish in time"
        case let .mainCheckoutUnknown(detail): "main checkout not found: \(detail)"
        case let .sourceAppInvalid(detail): "source app is not usable: \(detail)"
        case let .existingCopyNotOurs(path): "refusing to replace \(path): its Info.plist is not the copy's"
        case let .copyVerificationFailed(detail): "the copy failed verification: \(detail)"
        case let .processConflicts(list): "process conflicts: " + list.joined(separator: "; ")
        case let .fixtureFailed(detail): "fixtures: \(detail)"
        case let .lockNotHeld(detail): "heavy lock not held: \(detail)"
        case let .launchFailed(detail): "launching the copy failed: \(detail)"
        case .copyDied: "the copy is no longer running"
        case let .safetyRefusal(detail): "safety refusal: \(detail)"
        case let .cleanupIncomplete(items): "cleanup incomplete: " + items.joined(separator: "; ")
        case let .selfTestFailed(detail): "guard self-test failed: \(detail)"
        case let .imageFailed(detail): "image: \(detail)"
        case let .quitFailed(detail): "quitting the copy failed: \(detail)"
        case let .notAFixture(path): "safety refusal: \(path) is not inside the fixtures folder"
        case let .exploreLockTaken(detail): "explore lock taken: \(detail)"
        case let .exploreTookFocus(reason): "\(reason). \(ExploreFocusCheck.stopAdvice)"
        }
    }

    var isAbort: Bool {
        switch self {
        case .processConflicts, .copyDied, .safetyRefusal, .quitFailed, .notAFixture, .exploreTookFocus: true
        default: false
        }
    }
}
