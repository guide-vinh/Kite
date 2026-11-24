import CoreKit
import Foundation
@testable import Kite
import Testing

/// The "files not included" notice (G2-B scope addition, FR-GIT-22): a count and its reasons, short, and every file in
/// its help, in English and Vietnamese.
struct SessionExclusionTextTests {
    private static func exclusion(_ path: String, _ reason: GitSnapshotExclusionReason) -> GitSnapshotExclusion {
        GitSnapshotExclusion(path: GitRepositoryPath(path), reason: reason)
    }

    /// Every reason, mixed and out of order: the line counts them in a fixed order.
    private static let mixed = [
        exclusion("pipe", .notARegularFile),
        exclusion("big.bin", .tooLarge(bytes: 9_000_000)),
        exclusion("vendor/engine/", .nestedRepository),
        exclusion("gone.txt", .vanished),
        exclusion("dist.zip", .tooLarge(bytes: 7_000_000)),
        exclusion("secret.txt", .unreadable),
    ]

    @Test func everyReasonMixedInEnglish() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        let notice = SessionChangesNotice.filesExcluded(Self.mixed)
        #expect(notice.text(bundle: bundle, locale: locale) == "6 files not included: 2 too large, "
            + "1 nested repository, 1 not a regular file, 1 removed meanwhile, 1 unreadable")
        #expect(notice.help(bundle: bundle, locale: locale) == [
            "pipe: not a regular file", "big.bin: too large", "vendor/engine/: nested repository",
            "gone.txt: removed meanwhile", "dist.zip: too large", "secret.txt: unreadable",
        ].joined(separator: "\n"))
    }

    @Test func pluralsInEnglish() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        let one = SessionChangesNotice.filesExcluded([Self.exclusion("a/", .nestedRepository)])
        #expect(one.text(bundle: bundle, locale: locale) == "1 file not included: 1 nested repository")
        let two = SessionChangesNotice.filesExcluded([
            Self.exclusion("a/", .nestedRepository), Self.exclusion("b/", .nestedRepository),
            Self.exclusion("p", .notARegularFile), Self.exclusion("q", .notARegularFile),
        ])
        #expect(two.text(bundle: bundle, locale: locale)
            == "4 files not included: 2 nested repositories, 2 not regular files")
    }

    @Test func everyReasonMixedInVietnamese() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        let notice = SessionChangesNotice.filesExcluded(Self.mixed)
        #expect(notice.text(bundle: bundle, locale: locale) == "Không gồm 6 tệp: 2 quá lớn, "
            + "1 kho git lồng bên trong, 1 không phải tệp thường, 1 đã bị xoá giữa chừng, 1 không đọc được")
        #expect(notice.help(bundle: bundle, locale: locale)?.hasPrefix("pipe: không phải tệp thường\n") == true)
    }

    @Test func otherNoticesHaveNoHelp() {
        #expect(SessionChangesNotice.takenAfterStart.help() == nil)
        #expect(SessionChangesNotice.otherSession(name: "x").help() == nil)
    }
}
