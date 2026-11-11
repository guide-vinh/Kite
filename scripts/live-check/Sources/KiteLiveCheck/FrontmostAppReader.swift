import AppKit
import ApplicationServices
import LiveCheckCore

/// Reads the frontmost app's bundle id three ways (read-only, no input) and `FrontmostResolution` combines them
/// strictly: Accessibility's focused application (needs the Accessibility permission; on this Mac it answers
/// `kAXErrorCannotComplete` -25204 / `kAXErrorNoValue` -25212 for the system-wide element, so it is often
/// unavailable), NSWorkspace's frontmost application (a cached property updated by workspace notifications, which
/// the CLI's main run loop processes while it awaits: `guard-selftest` proves that), and the owner of the window
/// server's front normal window (fresh on every call). Any one reading that is not the copy refuses input.
@MainActor
struct FrontmostAppReader {
    let identity: CopyIdentity

    /// The bundle id, or `nil` with the AX error code (`0` = success but not an application element).
    var accessibilityReading: (bundleID: String?, errorCode: Int32) {
        let systemWide = AXUIElementCreateSystemWide()
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &value)
        guard error == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return (nil, error.rawValue)
        }
        let element = unsafeDowncast(value, to: AXUIElement.self)
        var pid: pid_t = 0
        let pidError = AXUIElementGetPid(element, &pid)
        guard pidError == .success else { return (nil, pidError.rawValue) }
        return (NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, 0)
    }

    var accessibilityBundleID: String? {
        accessibilityReading.bundleID
    }

    var workspaceBundleID: String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    /// The bundle id of the app owning the front on-screen normal window (`WindowLocator.frontWindowOwnerPID`).
    var windowServerBundleID: String? {
        WindowLocator.frontWindowOwnerPID().flatMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
    }

    var frontmostBundleID: String? {
        FrontmostResolution.combined(
            [accessibilityBundleID, workspaceBundleID, windowServerBundleID], copyBundleID: identity.bundleID
        )
    }
}
