import AppKit

/// One accessibility notification a grid view posted through its seam (brief T15 tests).
struct AccessibilityPost: Equatable {
    let notification: NSAccessibility.Notification
    /// `.announcement` of an `.announcementRequested` post.
    let announcement: String?
    /// `.priority` of an `.announcementRequested` post.
    let priority: Int?
}
