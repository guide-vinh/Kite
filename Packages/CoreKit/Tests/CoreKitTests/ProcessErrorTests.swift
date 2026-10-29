@testable import CoreKit
import Foundation
import Testing

struct ProcessErrorTests {
    private static let executable = URL(
        fileURLWithPath: "tool-name",
        relativeTo: FileManager.default.temporaryDirectory
    )

    static let allCases: [ProcessError] = [
        .launchFailed(executable: executable, reason: "reason-text"),
        .timedOut(executable: executable, timeout: .seconds(5)),
        .cancelled(executable: executable),
    ]

    @Test(arguments: allCases)
    func descriptionIsNonEmptyAndNamesExecutable(error: ProcessError) throws {
        let description = try #require(error.errorDescription)
        #expect(!description.isEmpty)
        #expect(description.contains("tool-name"))
        #expect(!description.contains("%@"))
    }

    @Test func launchFailedIncludesReason() throws {
        let description = try #require(Self.allCases[0].errorDescription)
        #expect(description.contains("reason-text"))
    }

    @Test func vietnameseLocalizationExistsAndDiffersFromEnglish() throws {
        let key = "Could not start “%@”: %@"
        let englishPath = try #require(Bundle.module.path(forResource: "en", ofType: "lproj"))
        let vietnamesePath = try #require(Bundle.module.path(forResource: "vi", ofType: "lproj"))
        let english = try #require(Bundle(path: englishPath)).localizedString(forKey: key, value: nil, table: nil)
        let vietnamese = try #require(Bundle(path: vietnamesePath)).localizedString(forKey: key, value: nil, table: nil)
        #expect(english == "Could not start “%1$@”: %2$@")
        #expect(vietnamese != key)
        #expect(vietnamese != english)
        #expect(vietnamese.hasPrefix("Không thể"))
    }

    @Test func equatableComparesAssociatedValues() {
        #expect(Self.allCases[1] == .timedOut(executable: Self.executable, timeout: .seconds(5)))
        #expect(Self.allCases[1] != .timedOut(executable: Self.executable, timeout: .seconds(6)))
    }
}
