import CoreKit
import Foundation
import GitKit
import Testing

/// File names with spaces, Vietnamese diacritics and newlines, against real git.
struct CLIGitServicePathTests {
    @Test func unusualFileNames() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("names")
        try sandbox.write("dữ liệu.txt", "1\n", in: repository)
        try await sandbox.commitAll("tracked unicode", in: repository)
        try sandbox.write("dữ liệu.txt", "2\n", in: repository)
        let untrackedNames = ["with space.txt", "tệp mới.txt", "line\nbreak.txt", " leading space.txt"]
        for name in untrackedNames {
            try sandbox.write(name, "x\n", in: repository)
        }

        let result = try await sandbox.makeService().status(at: repository)

        #expect(result.status.unstaged == [.make("dữ liệu.txt", .unmodified, .modified)])
        let untracked = result.status.untracked
        #expect(untracked.count == untrackedNames.count)
        for name in untrackedNames {
            #expect(untracked.contains(.untracked(name)), "missing \(name.debugDescription)")
        }
    }
}
