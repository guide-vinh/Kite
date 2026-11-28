import ApplicationServices
import LiveCheckCore

/// LC8: right after every launch and relaunch of the copy, `AXEnhancedUserInterface` is set on its application
/// element (`InputGate.requestEnhancedUserInterface`) and read back, and the reading is logged
/// (`EnhancedUIReading`). Without it SwiftUI built no Accessibility tree for the project window's hosted content, and
/// the checks saw only the window buttons.
@MainActor
struct AccessibilityEnhancer {
    let console: Console

    @discardableResult
    func enable(pid: pid_t) -> EnhancedUIReading {
        let setCode = InputGate.requestEnhancedUserInterface(pid: pid)
        let (value, readCode) = AXElement.application(pid: pid).read(EnhancedUIReading.attribute)
        let reading = EnhancedUIReading(
            pid: pid, setCode: setCode.rawValue, readCode: readCode.rawValue, readBack: value as? Bool
        )
        console.line(reading.logLine)
        return reading
    }
}
