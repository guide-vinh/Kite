import CoreKit
import Testing

struct LoggerFactoryTests {
    @Test func keepsSubsystem() {
        let factory = LoggerFactory(subsystem: "test.subsystem")
        #expect(factory.subsystem == "test.subsystem")
    }

    @Test func categoriesWithSameNameAreEqual() {
        #expect(LogCategory(name: "A") == LogCategory(name: "A"))
        #expect(LogCategory(name: "A") != LogCategory(name: "B"))
    }
}
