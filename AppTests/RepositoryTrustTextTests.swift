import CoreKit
import Foundation
@testable import Kite
import Testing

/// GITTRUST: the trust sheet's texts in English and Vietnamese, and paths under the home folder shown with `~`.
struct RepositoryTrustTextTests {
    typealias Samples = RepositoryTrustSamples

    private func bundle(_ language: String) -> Bundle {
        LocalizedBundle.bundle(for: Locale(identifier: language))
    }

    @Test(arguments: ["en", "vi"])
    func everyActionHasItsOwnTitle(language: String) {
        let locale = Locale(identifier: language)
        let titles = RepositoryTrustAction.allCases.map {
            RepositoryTrustText.title($0, bundle: bundle(language), locale: locale)
        }
        #expect(Set(titles).count == RepositoryTrustAction.allCases.count)
        #expect(titles.allSatisfy { !$0.hasPrefix("git.trust.") }, "every key has a value")
    }

    @Test func englishAndVietnameseDiffer() {
        let english = RepositoryTrustText.trust(bundle: bundle("en"), locale: Locale(identifier: "en"))
        let vietnamese = RepositoryTrustText.trust(bundle: bundle("vi"), locale: Locale(identifier: "vi"))
        #expect(english == "Trust and Continue")
        #expect(vietnamese == "Tin cậy và tiếp tục")
        #expect(RepositoryTrustText.title(.commit, bundle: bundle("en"), locale: Locale(identifier: "en"))
            == "This repository runs its own code on commit")
    }

    @Test func itemsShowHookNamesAndKeysWithTheHomeAsTilde() {
        let en = bundle("en")
        let locale = Locale(identifier: "en")
        let lines = Samples.mixed.items.map {
            RepositoryTrustText.item($0, home: Samples.home, bundle: en, locale: locale)
        }
        #expect(lines == [
            "Hook: pre-commit",
            "gpg.program = ~/.local/bin/sign-commits",
            "filter.vault.clean = sh ~/tools/vault.sh --encrypt",
            "merge.lockfile.driver = lockmerge %O %A %B",
        ])
        #expect(RepositoryTrustText.abbreviatingHome(in: "/home/sample", home: Samples.home) == "~")
        #expect(RepositoryTrustText.abbreviatingHome(in: "/home/samples/x", home: Samples.home) == "/home/samples/x")
    }

    @Test func theNoteMentionsTheHooklessButtonOnlyWhenOffered() {
        let en = bundle("en")
        let locale = Locale(identifier: "en")
        let plain = RepositoryTrustText.note(offersRunWithoutHooks: false, bundle: en, locale: locale)
        let hooks = RepositoryTrustText.note(offersRunWithoutHooks: true, bundle: en, locale: locale)
        #expect(!plain.contains("Run Without Repository Hooks"))
        #expect(hooks.contains("Run Without Repository Hooks"))
    }
}
