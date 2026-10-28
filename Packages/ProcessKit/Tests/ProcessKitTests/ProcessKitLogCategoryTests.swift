import CoreKit
import ProcessKit
import Testing

struct ProcessKitLogCategoryTests {
    @Test func categoryIsNamedAfterKit() {
        #expect(LogCategory.processKit.name == "ProcessKit")
    }
}
