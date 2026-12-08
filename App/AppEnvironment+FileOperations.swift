import CoreKit
import FileSystemKit
import Foundation

/// The composition root's file operations wiring.
extension AppEnvironment {
    /// The file operations of every workspace. Under test a move to the Trash refuses: no hosted test reaches the real
    /// Trash through the composition root.
    static func fileOperations(isUnderTest: Bool, loggerFactory: LoggerFactory) -> any FileOperating {
        let fileOperator = FileManagerFileOperator(loggerFactory: loggerFactory)
        return isUnderTest ? InertTrashFileOperator(base: fileOperator) : fileOperator
    }

    /// Copies dropped files into a project. Under test its Trash refuses too.
    static func fileImporter(isUnderTest: Bool, loggerFactory: LoggerFactory) -> any FileImporting {
        guard isUnderTest else {
            return FileManagerFileImporter(loggerFactory: loggerFactory)
        }
        return FileManagerFileImporter(loggerFactory: loggerFactory) { _ in
            throw CocoaError(.fileWriteNoPermission)
        }
    }
}
