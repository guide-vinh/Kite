import CoreKit
import Testing

struct FileNameValidatorTests {
    @Test(arguments: ["", " ", "   ", "\t", "\n", ".", "..", "a/b", "/", "src/", "a:b", ":", "a\u{0}b"])
    func rejectsInvalidNames(name: String) {
        #expect(!FileNameValidator.isValid(name))
        #expect(throws: FileSystemError.invalidName(name)) {
            try FileNameValidator.validate(name)
        }
    }

    @Test(arguments: [
        "notes.txt", "my file.txt", " leading space", "Tiếng Việt.md", "đường dẫn", "🚀 launch.swift",
        ".env", ".gitignore", "...", "a..b", "README",
    ])
    func acceptsValidNames(name: String) throws {
        #expect(FileNameValidator.isValid(name))
        try FileNameValidator.validate(name)
    }

    @Test func acceptsExactlyTheByteLimit() throws {
        let name = String(repeating: "a", count: FileNameValidator.maxByteCount)
        #expect(name.utf8.count == 255)
        try FileNameValidator.validate(name)
    }

    @Test func rejectsOneByteOverTheLimit() {
        let name = String(repeating: "a", count: FileNameValidator.maxByteCount + 1)
        #expect(throws: FileSystemError.invalidName(name)) {
            try FileNameValidator.validate(name)
        }
    }

    /// The limit counts UTF-8 bytes, not characters: "ệ" is 3 bytes, so 85 fit (255 bytes) and 86 do not.
    @Test func limitCountsUTF8BytesNotCharacters() {
        let fits = String(repeating: "ệ", count: 85)
        let tooLong = String(repeating: "ệ", count: 86)
        #expect(fits.utf8.count == 255)
        #expect(FileNameValidator.isValid(fits))
        #expect(!FileNameValidator.isValid(tooLong))
    }
}
