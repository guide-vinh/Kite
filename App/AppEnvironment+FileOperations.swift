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
}
