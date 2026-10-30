/// How a test key-down event is built: directly by AppKit, or as a `CGEvent` converted by `NSEvent(cgEvent:)`
/// (the path OpenKey's posted events take into the app).
enum KeyEventBuilder: String, CaseIterable, Sendable {
    case appKit
    case coreGraphics
}
