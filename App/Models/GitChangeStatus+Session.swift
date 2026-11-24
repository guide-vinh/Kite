import CoreKit

extension GitChangeStatus {
    /// The badge of a session change: a file untracked at the start and added since reads "A".
    init(sessionKind kind: GitSessionChangeKind) {
        switch kind {
        case .added: self = .added
        case .modified: self = .modified
        case .deleted: self = .deleted
        case .renamed: self = .renamed
        case .copied: self = .copied
        case .typeChanged: self = .typeChanged
        }
    }
}
