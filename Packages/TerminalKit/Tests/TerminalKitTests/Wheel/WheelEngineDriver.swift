import AppKit

/// One engine's view in the wheel harness (brief KX-07).
@MainActor
protocol WheelEngineDriver: AnyObject {
    var name: String { get }
    /// Output into the engine and what the main thread does for it; returns the main thread's CPU ms.
    func feed(_ chunk: [UInt8]) -> Double
    /// One scroll event, as AppKit delivers it.
    func wheel(_ event: NSEvent)
    /// One pass of AppKit's display cycle.
    func display()
    /// Bytes written toward the program so far (wheel reports, arrows).
    var sentBytes: Int { get }
    /// Lines scrolled toward older output (only differences between readings mean something).
    var scrollPosition: Int { get }
    /// Rows drawn by each display that drew (Kite; empty for SwiftTerm, which draws its whole dirty rect).
    var redrawnRows: [Int] { get }
    func close()
}
