import Foundation

/// One file to show in a project's workspace (`FileOpenRouter`), kept while that workspace does not exist yet.
/// `selects`: the file lies inside that project, so the tree / Changes selection moves to it as a tree click would.
struct FileOpenDelivery: Sendable, Equatable {
    let file: URL
    let selects: Bool
}
