import Foundation

/// Which process serves the copy's open panel (rows L, L2.sfo.panel), as a pure decision.
///
/// HARNESS2: the panel is a shell window of the copy; its file browser and the Go to sheet live in an instance of
/// AppKit's `com.apple.appkit.xpc.openAndSavePanelService`, one instance per client app (Activity Monitor shows it as
/// "Open and Save Panel Service (<app>)"). ⇧⌘G posted to the copy's PID never reached that browser (LC5, LC7, AXSLOT).
/// The harness may also send input to the copy's own instance, and only to it: the process whose executable is that
/// service and for which the copy's PID is the responsible process (what Activity Monitor reads), never an instance
/// that serves another app.
public enum OpenPanelServiceMatch {
    /// The service's executable name (the last path component of its executable).
    public static let executableName = "com.apple.appkit.xpc.openAndSavePanelService"
    /// Its bundle id (the same text).
    public static let bundleID = "com.apple.appkit.xpc.openAndSavePanelService"

    /// `executablePath` belongs to the open and save panel service and `responsiblePID` is the copy's PID.
    public static func isCopysService(executablePath: String?, responsiblePID: Int32?, copyPID: Int32) -> Bool {
        guard let executablePath, let responsiblePID, copyPID > 0 else { return false }
        let name = URL(fileURLWithPath: executablePath).lastPathComponent
        return name == executableName && responsiblePID == copyPID
    }

    /// A frontmost reading: the copy's own service instance reads as the copy (its Go to sheet has the keys while
    /// the copy's panel is up); any other process, another app's instance too, keeps its own bundle id.
    public static func reading(bundleID: String?, isCopysService: Bool, copyBundleID: String) -> String? {
        bundleID == Self.bundleID && isCopysService ? copyBundleID : bundleID
    }
}
