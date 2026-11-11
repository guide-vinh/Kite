import Foundation
@testable import Kite
import Testing

/// The workspace strings the Vietnamese window renders showed in English (brief 43 A4: `mw-*-vi-*`,
/// `fs-workspace-*-vi-*`): the views built them with `String(localized:)` and only a `locale`, which formats values
/// but does not pick the table, so they followed the test host's language instead of the view's `\.locale`. Each is
/// now read from the `.lproj` of the view's locale (`LocalizedBundle`), exactly as these calls do.
struct VietnameseWorkspaceStringsTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let english = Locale(identifier: "en")

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: Self.vietnamese)
    }

    @Test func navigatorChipsAreVietnamese() {
        #expect(SidebarNavigatorItem.files.title(in: Self.vietnamese) == "Tệp")
        #expect(SidebarNavigatorItem.changes.title(in: Self.vietnamese) == "Thay đổi")
        #expect(SidebarNavigatorItem.files.title(in: Self.english) == "Files")
        #expect(SidebarNavigatorItem.changes.title(in: Self.english) == "Changes")
    }

    @Test func changesAccessibilityTitleIsVietnamese() {
        #expect(ChangesTabTitle.text(count: 0, bundle: bundle, locale: Self.vietnamese) == "Thay đổi")
        #expect(ChangesTabTitle.text(count: 9, bundle: bundle, locale: Self.vietnamese) == "Thay đổi (9)")
    }

    @Test func binaryNoticeIsVietnamese() {
        let text = EditorNotice.binary.message(bundle: bundle, locale: Self.vietnamese)
        #expect(text == "Tệp nhị phân — không hiển thị trong trình soạn thảo")
        #expect(!text.contains("Binary file"))
    }

    @Test func watcherBannerIsVietnamese() {
        let root = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)
        let text = WatchFailure(root: root, error: .watchFailed(root)).message(bundle: bundle, locale: Self.vietnamese)
        #expect(text == "Không thể theo dõi thay đổi trong “/Developer/Kite”.")
        #expect(WatchFailure.retryTitle(bundle: bundle, locale: Self.vietnamese) == "Thử lại")
    }
}
