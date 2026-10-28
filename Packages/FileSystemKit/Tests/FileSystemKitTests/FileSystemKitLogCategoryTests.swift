import CoreKit
import FileSystemKit
import Testing

struct FileSystemKitLogCategoryTests {
    @Test func categoryIsNamedAfterKit() {
        #expect(LogCategory.fileSystemKit.name == "FileSystemKit")
    }
}
