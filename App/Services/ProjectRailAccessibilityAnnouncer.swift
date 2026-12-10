import SwiftUI

/// Posts rail announcements through SwiftUI's accessibility notifications (spoken by VoiceOver; nothing happens
/// without an assistive technology).
@MainActor
final class ProjectRailAccessibilityAnnouncer: ProjectRailAnnouncing {
    func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}
