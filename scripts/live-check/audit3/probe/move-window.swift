// TELEX2 diagnostic (hosted runner only): moves the front window of the app with bundle id argv[1] to x, y (top-left,
// screen points) through Accessibility, so a step file can click into it. Usage: move-window <bundle id> <x> <y>.
import AppKit

let args = CommandLine.arguments
guard args.count == 4, let x = Double(args[2]), let y = Double(args[3]),
      let app = NSRunningApplication.runningApplications(withBundleIdentifier: args[1]).first
else {
    print("move-window: usage or app not running"); exit(1)
}

let element = AXUIElementCreateApplication(app.processIdentifier)
var windows: CFTypeRef?
AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windows)
guard let first = (windows as? [AXUIElement])?.first else {
    print("move-window: no window"); exit(1)
}

var point = CGPoint(x: x, y: y)
if let value = AXValueCreate(.cgPoint, &point) {
    print("move-window: \(AXUIElementSetAttributeValue(first, kAXPositionAttribute as CFString, value).rawValue)")
}
