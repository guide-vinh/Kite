import CoreKit

extension ChatTranscriptEvent {
    /// The case name, for the log (never a path or content).
    var logLabel: String {
        switch self {
        case .delta: "delta"
        case .fileRemoved: "fileRemoved"
        case let .failed(error): "failed \(error.logLabel)"
        }
    }
}

extension ChatTranscriptError {
    /// The case name, for the log (never the path).
    var logLabel: String {
        switch self {
        case .notFound: "notFound"
        case .permissionDenied: "permissionDenied"
        case .unreadable: "unreadable"
        case .fileRemoved: "fileRemoved"
        case .contentUnavailable: "contentUnavailable"
        }
    }

    var isNotFound: Bool {
        if case .notFound = self {
            return true
        }
        return false
    }
}
