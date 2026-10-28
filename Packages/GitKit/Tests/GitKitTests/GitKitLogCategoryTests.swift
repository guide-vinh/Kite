import CoreKit
import GitKit
import Testing

struct GitKitLogCategoryTests {
    @Test func categoryIsNamedAfterKit() {
        #expect(LogCategory.gitKit.name == "GitKit")
    }
}
