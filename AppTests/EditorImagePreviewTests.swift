import CoreKit
import Foundation
@testable import Kite
import Testing

/// Image files in the editor area (FR-EDIT-38): a decodable image of a previewable format opens as a read-only image
/// (decoded off the main thread within the preview limits; not dirty, Save disabled); bad data shows the undecodable
/// notice; an image over the limits or an unreadable one falls back to the text service's result (the binary notice);
/// other files never reach the image loader.
@MainActor
struct EditorImagePreviewTests {
    private static let image = EditorFixture.folder.appending(path: "Icon.PNG", directoryHint: .notDirectory)

    @Test func aDecodableImageOpensAsAReadOnlyImage() async throws {
        let fixture = EditorFixture()
        try fixture.images.setImage(width: 64, height: 32, fileSize: 2048, for: Self.image)
        #expect(await fixture.editor.open(Self.image), "Get Info applies to an image")
        let preview = try #require(fixture.editor.image)
        #expect(preview.image.pixelWidth == 64)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == nil)
        #expect(!fixture.editor.isDirty)
        #expect(!fixture.editor.canSave)
        #expect(await !fixture.editor.save(), "nothing to save")
        #expect(fixture.service.loads.isEmpty, "the text service never reads the image")
        #expect(fixture.images.calls == [
            FakeImageFileLoader.Call(url: Self.image, limits: Limits.previewImages, onMainThread: false),
        ])
    }

    /// AUDIT3 IM2: a damaged image says why it is not shown (and the view offers Reveal in Finder), instead of the
    /// plain binary notice; the text service never reads it.
    @Test func anUndecodableImageSaysWhy() async throws {
        let fixture = EditorFixture()
        fixture.images.setResult(.undecodable, for: Self.image)
        fixture.service.setLoad(.success(.binary(size: 2048)), for: Self.image)
        #expect(await fixture.editor.open(Self.image), "Get Info applies")
        #expect(fixture.editor.image == nil)
        #expect(fixture.editor.document == nil)
        #expect(fixture.editor.notice == .imageUndecodable)
        #expect(fixture.editor.notice?.replacesEditor == true)
        #expect(fixture.service.loads.isEmpty)
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(EditorNotice.imageUndecodable.message(bundle: english, locale: Locale(identifier: "en"))
            == "Can't display this image (damaged or unsupported)")
        #expect(EditorNotice.imageUndecodable.message(bundle: vietnamese, locale: Locale(identifier: "vi"))
            == "Không thể hiển thị hình ảnh này (bị hỏng hoặc không được hỗ trợ)")
    }

    @Test(arguments: [ImageFileLoadResult.tooLarge, .unreadable])
    func otherwiseTheBinaryNoticeAsBefore(result: ImageFileLoadResult) async {
        let fixture = EditorFixture()
        fixture.images.setResult(result, for: Self.image)
        fixture.service.setLoad(.success(.binary(size: 2048)), for: Self.image)
        #expect(await fixture.editor.open(Self.image))
        #expect(fixture.editor.image == nil)
        #expect(fixture.editor.notice == .binary)
        #expect(fixture.service.loads == [Self.image])
    }

    @Test func otherFilesNeverReachTheImageLoader() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let svg = EditorFixture.folder.appending(path: "logo.svg", directoryHint: .notDirectory)
        fixture.service.setText("<svg/>", at: svg, fingerprint: FakeTextFileService.fingerprint(2))
        await fixture.editor.open(svg)
        #expect(fixture.editor.document?.url == svg, "SVG stays text")
        #expect(fixture.images.calls.isEmpty)
    }

    @Test func openingAnotherFileReplacesTheImageAndReselectingKeepsIt() async throws {
        let fixture = EditorFixture()
        try fixture.images.setImage(width: 8, height: 8, fileSize: 100, for: Self.image)
        await fixture.editor.open(Self.image)
        let preview = try #require(fixture.editor.image)
        await fixture.editor.open(Self.image)
        #expect(fixture.editor.image === preview, "the same image is not decoded again")
        #expect(fixture.images.calls.count == 1)
        _ = try await fixture.openFile()
        #expect(fixture.editor.image == nil)
        #expect(fixture.editor.document != nil)
    }

    @Test func anImageOpensInATabLikeAnyFile() async throws {
        let fixture = EditorTabsFixture()
        try fixture.images.setImage(width: 16, height: 16, fileSize: 300, for: Self.image)
        await fixture.tabs.open(Self.image, mode: .permanent)
        let tab = try #require(fixture.tabs.activeTab)
        #expect(tab.url == Self.image)
        #expect(tab.editor.image != nil)
        #expect(!fixture.tabs.isDirty)
        #expect(fixture.tabs.activeEditor?.canSave == false)
        #expect(!fixture.tabs.canToggleMarkdownPreview)
        await fixture.tabs.closeActive()
        #expect(fixture.tabs.tabs.isEmpty, "closes without a question")
    }

    @Test func anOpenImageFollowsARename() async throws {
        let fixture = EditorFixture()
        try fixture.images.setImage(width: 8, height: 8, fileSize: 100, for: Self.image)
        await fixture.editor.open(Self.image)
        let renamed = EditorFixture.folder.appending(path: "Logo.png", directoryHint: .notDirectory)
        #expect(fixture.editor.documentMoved(from: Self.image, to: renamed) == renamed)
        #expect(fixture.editor.image?.url == renamed)
    }
}
