import CoreKit
import Foundation
@testable import GitKit
import Testing

struct GitLastCommitParserTests {
    @Test func readsTheFourFields() throws {
        let output = Data("abcdef0123\0abcdef0\0Tiêu đề\0Tiêu đề\n\nThân\n\0".utf8)
        #expect(try GitLastCommitParser.parse(output) == GitCommitSummary(
            oid: "abcdef0123", shortOID: "abcdef0", subject: "Tiêu đề", message: "Tiêu đề\n\nThân"
        ))
    }

    @Test(arguments: ["", "abc\0abc\0subject\0", "abc\0abc\0subject\0message", "\0\0s\0m\0", "a\0b\0c\0d\0e\0"])
    func anythingElseIsAParseFailure(output: String) {
        #expect(throws: GitError.self) {
            try GitLastCommitParser.parse(Data(output.utf8))
        }
    }
}
