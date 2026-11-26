import ApplicationServices
import Foundation
import LiveCheckCore

/// After a FAIL (brief LC4): tells "the copy's main thread does not answer" apart from "the harness looked for the
/// wrong thing". Read-only: one Accessibility read of the application element with a short messaging timeout; an
/// unanswered read (`kAXErrorCannotComplete`) means the copy is not serving its event loop (LC2 night: every AX read
/// came back empty and every `terminate()` needed a force quit), and then `sample` records the copy's stacks into the
/// evidence folder. Sends nothing to the copy, needs no focus.
@MainActor
struct CopyHangProbe {
    let context: CheckContext

    /// `nil` when the copy answers; else the note for the result line (with the sample file, when written).
    func noteIfUnresponsive() async -> String? {
        guard context.copyIsAlive else { return nil }
        let element = AXUIElementCreateApplication(context.pid)
        AXUIElementSetMessagingTimeout(element, Float(Timing.hangProbeTimeoutSeconds))
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value)
        guard error == .cannotComplete else { return nil }
        let file = context.evidence.folder
            .appendingPathComponent(EvidenceNaming.hangSampleName(checkID: context.currentCheckID))
        let sampled = await sample(to: file)
        let location = sampled ? "stacks in \(file.lastPathComponent)" : "sample could not be written"
        return "the copy did not answer Accessibility (AXError \(error.rawValue)): its main thread is not serving "
            + "events; \(location)"
    }

    private func sample(to file: URL) async -> Bool {
        do {
            let tool = try context.tools.tool("sample")
            let seconds = String(Timing.hangSampleSeconds)
            let result = try await context.tools.shell.run(
                tool, [String(context.pid), seconds, "-mayDie", "-file", file.path]
            )
            return result.succeeded && FileManager.default.fileExists(atPath: file.path)
        } catch {
            context.log("hang sample: \(error.localizedDescription)")
            return false
        }
    }
}
