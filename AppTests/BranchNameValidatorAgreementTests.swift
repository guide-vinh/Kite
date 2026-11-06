import CoreKit
import Foundation
@testable import Kite
import Testing

/// Git stays the authority: on every name of the table, real `git check-ref-format --branch` and the validator agree.
@MainActor
struct BranchNameValidatorAgreementTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    @Test func theValidatorAgreesWithRealGit() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        let names = BranchNameValidatorTests.valid + BranchNameValidatorTests.invalid + BranchNameValidatorTests.slashes
        for name in names {
            let accepted = try await repository.succeeds(["check-ref-format", "--branch", name])
            let validated = BranchNameValidator.problem(with: name, existing: []) == nil
            #expect(accepted == validated, "\(name.debugDescription): git \(accepted), validator \(validated)")
        }
    }
}
