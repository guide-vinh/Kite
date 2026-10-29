import Foundation
@testable import Kite
import Testing

/// The project path in the no-selection summary uses the injected home for `~` and drops the folder's trailing "/".
struct ProjectDisplayPathTests {
    private let home = URL(filePath: "/Users/someone", directoryHint: .isDirectory)

    @Test func abbreviatesHomeAndDropsTheTrailingSlash() {
        let project = Project(url: URL(filePath: "/Users/someone/Developer/Kite", directoryHint: .isDirectory))
        #expect(project.displayPath(home: home) == "~/Developer/Kite")
    }

    @Test func keepsPathsOutsideHome() {
        let project = Project(url: URL(filePath: "/Volumes/Work/Kite", directoryHint: .isDirectory))
        #expect(project.displayPath(home: home) == "/Volumes/Work/Kite")
    }

    @Test func siblingOfHomeIsNotAbbreviated() {
        let project = Project(url: URL(filePath: "/Users/someoneelse/Kite", directoryHint: .isDirectory))
        #expect(project.displayPath(home: home) == "/Users/someoneelse/Kite")
    }

    @Test func homeItselfIsTilde() {
        #expect(Project(url: home).displayPath(home: home) == "~")
    }
}
