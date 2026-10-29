@testable import CoreKit
import Foundation
import Testing

/// The `GitError` cases added for the git services (step 4).
struct GitErrorServiceCaseTests {
    /// The single-language sub-bundle of `Bundle.module`, independent of the machine's preferred languages.
    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test func gitNotFoundExactMessages() throws {
        #expect(
            try GitError.gitNotFound.localizedMessage(bundle: languageBundle("en"))
                == "Git was not found. Install Git or check your PATH."
        )
        #expect(
            try GitError.gitNotFound.localizedMessage(bundle: languageBundle("vi"))
                == "Không tìm thấy Git. Hãy cài Git hoặc kiểm tra PATH."
        )
    }

    static let processErrors: [ProcessError] = [
        .timedOut(executable: URL(fileURLWithPath: "/fake/bin/git"), timeout: .seconds(30)),
        .cancelled(executable: URL(fileURLWithPath: "/fake/bin/git")),
        .launchFailed(executable: URL(fileURLWithPath: "/fake/bin/git"), reason: "denied"),
    ]

    @Test(arguments: processErrors)
    func processFailedUsesWrappedMessage(_ processError: ProcessError) throws {
        let wrapped = try #require(processError.errorDescription)
        #expect(GitError.processFailed(processError).errorDescription == wrapped)
        #expect(try GitError.processFailed(processError).localizedMessage(bundle: languageBundle("vi")) == wrapped)
    }
}
