import AppKit
import ApplicationServices
import LiveCheckCore

/// Reads the frontmost app's bundle id two ways (read-only, no input): Accessibility's focused application (needs the
/// Accessibility permission) and NSWorkspace's frontmost application; `FrontmostResolution` combines them strictly.
@MainActor
struct FrontmostAppReader {
    let identity: CopyIdentity

    var accessibilityBundleID: String? {
        let systemWide = AXUIElementCreateSystemWide()
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &value)
        guard error == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeDowncast(value, to: AXUIElement.self)
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    var workspaceBundleID: String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    var frontmostBundleID: String? {
        FrontmostResolution.combined(
            accessibility: accessibilityBundleID, workspace: workspaceBundleID, copyBundleID: identity.bundleID
        )
    }
}
