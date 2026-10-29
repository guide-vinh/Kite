@testable import CoreKit
import Foundation
import Testing

struct GitErrorLocalizationTests {
    static let allCases: [GitError] = [
        .notARepository,
        .parseFailed(detail: "unknown record type"),
        .commandFailed(exitCode: 128),
    ]

    /// The single-language sub-bundle of `Bundle.module`, independent of the machine's preferred languages.
    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test(arguments: allCases)
    func englishAndVietnameseDiffer(_ error: GitError) throws {
        let english = try error.localizedMessage(bundle: languageBundle("en"))
        let vietnamese = try error.localizedMessage(bundle: languageBundle("vi"))
        #expect(!english.isEmpty)
        #expect(!vietnamese.isEmpty)
        #expect(english != vietnamese)
        #expect(!english.hasPrefix("git.error."))
        #expect(!vietnamese.hasPrefix("git.error."))
    }

    @Test func exactMessages() throws {
        let english = try languageBundle("en")
        let vietnamese = try languageBundle("vi")
        #expect(GitError.notARepository.localizedMessage(bundle: english) == "This folder is not a git repository.")
        #expect(GitError.notARepository.localizedMessage(bundle: vietnamese) == "Thư mục này không phải là kho git.")
        #expect(
            GitError.commandFailed(exitCode: 128).localizedMessage(bundle: english)
                == "Git command failed (exit code 128)."
        )
        #expect(
            GitError.commandFailed(exitCode: 128).localizedMessage(bundle: vietnamese)
                == "Lệnh git thất bại (mã thoát 128)."
        )
    }

    @Test func parseFailedDoesNotExposeDetail() throws {
        let error = GitError.parseFailed(detail: "secret-detail")
        let description = try #require(error.errorDescription)
        #expect(!description.isEmpty)
        #expect(!description.contains("secret-detail"))
    }
}
