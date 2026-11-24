import CoreKit
import Foundation

/// The groups of the Run segment's task list (step 47, FR-RUN-05), in display order: Makefile targets, package scripts,
/// Swift package tasks.
enum RunTaskGroup: Sendable, Equatable, Hashable, CaseIterable {
    case make
    case scripts
    case swift

    init(kind: ProjectTaskKind) {
        switch kind {
        case .make: self = .make
        case .packageScript: self = .scripts
        case .swiftPackage: self = .swift
        }
    }
}
