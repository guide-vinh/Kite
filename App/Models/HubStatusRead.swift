import Foundation

/// A project's `docs/slp/STATUS.md` read and parsed (HUBV2), or why not.
enum HubStatusRead: Sendable, Equatable {
    /// `modified`: the file's modification date, the row's "last report" time.
    case loaded(HubStatusFile, modified: Date?)
    case problem(HubFileProblem)

    var file: HubStatusFile? {
        if case let .loaded(file, _) = self {
            return file
        }
        return nil
    }

    var problem: HubFileProblem? {
        if case let .problem(problem) = self {
            return problem
        }
        return nil
    }
}
