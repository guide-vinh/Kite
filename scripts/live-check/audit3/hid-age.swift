import CoreGraphics

// AUDIT3 touch guard: the smallest age (ms) of the last hardware key, modifier, click, move or scroll event in the
// HID system state. PID-posted harness events do not change it (unlike IOHIDSystem's HIDIdleTime, which they reset).
let kinds: [CGEventType] = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .mouseMoved, .scrollWheel]
let age = kinds.map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 0
print(Int(age * 1000))
