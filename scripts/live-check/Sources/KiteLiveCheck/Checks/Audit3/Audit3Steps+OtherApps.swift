import AppKit
import ApplicationServices

/// FIXBASICS6: a step file that brings other apps forward (Reveal in Finder, Open with Default App) cleans up after
/// itself, so their windows do not cover or take the front from the rows after it (basics2/w01-window's Dock click
/// landed while TextEdit and a Finder window from f03 were up).
///
///     closeapp <bundle id part> (hosted only: Finder's windows closed by their close buttons, any other app quit)
///
/// Finder's close buttons go through `InputGate.pressFinderClose` (the only input sender); quitting another app is
/// `NSRunningApplication.terminate`, no input. Hosted runner only.
extension Audit3Steps {
    private static let finderBundleID = "com.apple.finder"
    private static let closeAppWait: Duration = .seconds(3)

    func closeOtherApp(_ part: String) async throws {
        guard InputGate.isHostedRunner else {
            throw InputGateError.needsIdle("closeapp: closes other apps' windows; hosted only")
        }
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.bundleIdentifier?.contains(part) == true && $0.processIdentifier != gate.pid
        }
        for app in running {
            if app.bundleIdentifier == Self.finderBundleID {
                try closeWindows(of: app.processIdentifier)
            } else {
                context.log("closeapp: quit \(app.bundleIdentifier ?? "?"): \(app.terminate())")
            }
        }
        _ = try await Waiter.until(timeout: Self.closeAppWait) {
            running.allSatisfy { $0.isTerminated || WindowLocator.windows(pid: $0.processIdentifier).isEmpty }
        }
        let left = running.flatMap { WindowLocator.windows(pid: $0.processIdentifier).map { $0.title ?? "-" } }
        context.log("closeapp \(part): windows left \(left)")
    }

    private func closeWindows(of pid: pid_t) throws {
        for window in AXElement.application(pid: pid).windows {
            guard let button = window.element(kAXCloseButtonAttribute) else {
                continue
            }
            let result = try gate.pressFinderClose(button, finder: pid)
            context.log("closeapp: Finder window \(window.string(kAXTitleAttribute) ?? "-"): \(result.rawValue)")
        }
    }
}
