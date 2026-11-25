import Foundation

/// SwiftUI's named Accessibility actions reach AX as `Name:<name>\nTarget:…\nSelector:…`; this matches one by name.
public enum V1ActionName {
    public static func matches(_ actionName: String, _ name: String) -> Bool {
        actionName == name || actionName == "Name:\(name)" || actionName.hasPrefix("Name:\(name)\n")
    }
}
