@testable import CoreKit
import Testing

struct GitTreeIDTests {
    @Test(arguments: [
        String(repeating: "a", count: 40),
        "4b825dc642cb6eb9a060e54bf8d69288fbee4904",
        String(repeating: "0123456789abcdef", count: 4),
    ])
    func acceptsSHA1AndSHA256(_ hex: String) throws {
        #expect(try GitTreeID(hex: hex).hex == hex)
        #expect(try GitTreeID(hex: hex).description == hex)
    }

    @Test(arguments: [
        "",
        String(repeating: "a", count: 39),
        String(repeating: "a", count: 41),
        String(repeating: "a", count: 63),
        String(repeating: "A", count: 40),
        String(repeating: "g", count: 40),
        String(repeating: "a", count: 39) + "\n",
        " " + String(repeating: "a", count: 39),
        String(repeating: "á", count: 40),
    ])
    func rejectsEverythingElse(_ hex: String) {
        #expect(throws: GitError.parseFailed(detail: "invalid object id")) {
            try GitTreeID(hex: hex)
        }
    }
}
