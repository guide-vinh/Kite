import CoreKit
import Foundation
@testable import Kite
import Testing

struct HomeAbbreviatedPathTests {
    private static let home = "/Users/x"

    @Test func pathUnderHomeStartsWithTilde() {
        #expect(HomeAbbreviatedPath.text(for: "/Users/x/Developer/Kite/App.swift", home: Self.home)
            == "~/Developer/Kite/App.swift")
    }

    @Test func homeItselfIsTilde() {
        #expect(HomeAbbreviatedPath.text(for: "/Users/x", home: Self.home) == "~")
        #expect(HomeAbbreviatedPath.text(for: "/Users/x/", home: Self.home) == "~")
    }

    @Test func homeWithTrailingSlashStillMatches() {
        #expect(HomeAbbreviatedPath.text(for: "/Users/x/a", home: "/Users/x/") == "~/a")
    }

    @Test func siblingSharingThePrefixIsNotAbbreviated() {
        #expect(HomeAbbreviatedPath.text(for: "/Users/xy/a", home: Self.home) == "/Users/xy/a")
    }

    @Test func pathOutsideHomeIsUnchanged() {
        #expect(HomeAbbreviatedPath.text(for: "/private/tmp/a", home: Self.home) == "/private/tmp/a")
    }

    @Test func rootOrEmptyHomeNeverAbbreviates() {
        #expect(HomeAbbreviatedPath.text(for: "/a", home: "/") == "/a")
        #expect(HomeAbbreviatedPath.text(for: "/a", home: "") == "/a")
    }

    @Test func fileDetailUsesTheInjectedHome() {
        let info = FileInfo(
            url: URL(filePath: "/Users/x/Kite/README.md"),
            isDirectory: false,
            size: 1,
            modificationDate: nil
        )
        let detail = FileDetail(info: info, locale: Locale(identifier: "en_US"), home: URL(filePath: Self.home))
        #expect(detail.path == "~/Kite/README.md")
    }
}
