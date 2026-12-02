import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G11 (FR-TERM-100…102): the terminal's image viewer decodes the shown file through the injected loader (never on the
/// main thread, within `Limits.previewImages`), says why when it cannot (missing, not an image, too large,
/// unreadable, no image at all) instead of a blank pane, steps with ←/→ within the printed images, takes the tab's
/// other images without reloading, reloads when the file's fingerprint changes (and when a missing file appears),
/// hands its files to Quick Look and gives the keyboard back on close. Fakes only.
@MainActor
struct TerminalImageViewerViewModelTests {
    private static let first = URL(filePath: "/tmp/renders/one.png")
    private static let second = URL(filePath: "/tmp/renders/two.png")
    private static let third = URL(filePath: "/tmp/renders/three.png")

    /// File fingerprints the viewer reads; `nil` is a missing file.
    final class Disk: Sendable {
        private let state = OSAllocatedUnfairLock<[URL: FileFingerprint]>(initialState: [:])

        func set(_ size: Int64?, for url: URL) {
            state
                .withLock { $0[url] = size.map { FileFingerprint(modificationDate: nil, size: $0, fileIdentifier: 1) } }
        }

        func fingerprint(_ url: URL) -> FileFingerprint? {
            state.withLock { $0[url] }
        }
    }

    private let images = FakeImageFileLoader()
    private let disk = Disk()
    private let quickLook = FakeQuickLookPresenter()
    private let viewer: TerminalImageViewerViewModel

    init() throws {
        let disk = disk
        viewer = TerminalImageViewerViewModel(
            images: images, fingerprint: { disk.fingerprint($0) }, quickLook: quickLook,
            reloadInterval: .seconds(3600), logger: Logger(subsystem: "kite.tests", category: "ImageViewer")
        )
        for url in [Self.first, Self.second, Self.third] {
            try images.setImage(width: 40, height: 30, fileSize: 100, for: url)
            disk.set(1, for: url)
        }
    }

    private func settle() async {
        await viewer.loadTask?.value
    }

    @Test func showDecodesOffTheMainThreadWithinThePreviewLimits() async {
        viewer.show([Self.first], at: 0)
        #expect(viewer.isOpen && viewer.focusRequest == 1)
        await settle()
        #expect(viewer.image?.url == Self.first && viewer.message == nil)
        #expect(viewer.image?.imageSize == CGSize(width: 40, height: 30))
        #expect(images.calls.map(\.limits) == [Limits.previewImages])
        #expect(images.calls.allSatisfy { !$0.onMainThread })
    }

    @Test(arguments: [
        (ImageFileLoadResult.undecodable, 1 as Int64?, TerminalImageViewerMessage.notAnImage(name: "one.png")),
        (.tooLarge, 1, .tooLarge(name: "one.png")),
        (.unreadable, nil, .missing(name: "one.png")),
        (.unreadable, 1, .unreadable(name: "one.png")),
    ])
    func aFileThatCannotBeShownSaysWhy(
        result: ImageFileLoadResult, size: Int64?, expected: TerminalImageViewerMessage
    ) async {
        images.setResult(result, for: Self.first)
        disk.set(size, for: Self.first)
        viewer.show([Self.first], at: 0)
        await settle()
        #expect(viewer.image == nil)
        #expect(viewer.message == expected)
    }

    @Test func everyMessageHasTextInBothLanguages() throws {
        let messages: [TerminalImageViewerMessage] = [
            .missing(name: "a.png"), .notAnImage(name: "a.png"), .tooLarge(name: "a.png"),
            .unreadable(name: "a.png"), .noImages,
        ]
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let texts = messages.map { $0.text(bundle: bundle, locale: Locale(identifier: language)) }
            #expect(Set(texts).count == messages.count, "\(language)")
            #expect(texts.prefix(4).allSatisfy { $0.contains("a.png") }, "\(language)")
            #expect(!texts.contains { $0.hasPrefix("terminal.") }, "\(language): no raw keys")
        }
    }

    @Test func arrowsStepWithinThePrintedImages() async {
        viewer.show([Self.first, Self.second, Self.third], at: 2)
        #expect(!viewer.canShowNext && viewer.canShowPrevious)
        viewer.showNext()
        #expect(viewer.index == 2, "nothing after the last")
        viewer.showPrevious()
        viewer.showPrevious()
        await settle()
        #expect(viewer.currentURL == Self.first && viewer.image?.url == Self.first)
        viewer.showPrevious()
        #expect(viewer.index == 0, "nothing before the first")
    }

    @Test func theTabsOtherImagesArriveWithoutAReload() async {
        viewer.show([Self.second], at: 0)
        await settle()
        let decoded = images.calls.count
        viewer.takeFiles([Self.first, Self.second, Self.third], around: Self.second)
        #expect(viewer.files.count == 3 && viewer.index == 1)
        #expect(images.calls.count == decoded)
        viewer.takeFiles([Self.first], around: Self.first)
        #expect(viewer.files.count == 3, "a list for another image is ignored")
    }

    @Test func aChangedFileIsDecodedAgainAndAnUnchangedOneIsNot() async throws {
        viewer.show([Self.first], at: 0)
        await settle()
        #expect(await viewer.reloadIfChanged() == false)
        disk.set(2, for: Self.first)
        try images.setImage(width: 80, height: 60, fileSize: 200, for: Self.first)
        #expect(await viewer.reloadIfChanged())
        #expect(viewer.image?.imageSize == CGSize(width: 80, height: 60))
        #expect(await viewer.reloadIfChanged() == false)
    }

    @Test func aMissingFileShowsOnceItIsWritten() async throws {
        disk.set(nil, for: Self.first)
        images.setResult(.unreadable, for: Self.first)
        viewer.show([Self.first], at: 0)
        await settle()
        #expect(viewer.message == .missing(name: "one.png"))
        disk.set(5, for: Self.first)
        try images.setImage(width: 10, height: 10, fileSize: 5, for: Self.first)
        #expect(await viewer.reloadIfChanged())
        #expect(viewer.image != nil && viewer.message == nil)
    }

    @Test func closeGivesTheKeyboardBackAndStopsWatching() async {
        var closed = 0
        viewer.onClose = { closed += 1 }
        viewer.show([Self.first], at: 0)
        await settle()
        viewer.close()
        #expect(!viewer.isOpen && viewer.image == nil && closed == 1)
        viewer.close()
        #expect(closed == 1, "closing a closed viewer does nothing")
        #expect(await viewer.reloadIfChanged() == false)
    }

    @Test func anImageFromMemoryShowsWithoutAFile() async throws {
        let decoded = try DecodedImage(image: FakeImageFileLoader.image(width: 64, height: 48), fileSize: 900)
        viewer.showImage(decoded, name: "Image 1")
        #expect(viewer.isOpen && viewer.focusRequest == 1)
        #expect(viewer.image?.imageSize == CGSize(width: 64, height: 48))
        #expect(viewer.memoryImageName == "Image 1" && viewer.currentURL == nil)
        #expect(images.calls.isEmpty, "nothing is read from disk")
        viewer.quickLookCurrent()
        #expect(quickLook.calls.isEmpty, "no file to look at")
        #expect(await viewer.reloadIfChanged() == false)
        viewer.show([Self.first], at: 0)
        #expect(viewer.memoryImageName == nil)
    }

    @Test func quickLookGetsThePrintedImagesAtTheShownOne() {
        viewer.show([Self.first, Self.second], at: 1)
        viewer.quickLookCurrent()
        #expect(quickLook.calls == [.init(files: [Self.first, Self.second], index: 1)])
        viewer.showMessage(.noImages)
        viewer.quickLookCurrent()
        #expect(quickLook.calls.count == 1, "nothing to show without a file")
        #expect(viewer.message == .noImages && viewer.currentURL == nil && viewer.isOpen)
    }

    @Test func thePositionTextInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(TerminalImageViewerText
            .position(2, of: 5, bundle: english, locale: Locale(identifier: "en")) == "2 of 5")
        #expect(TerminalImageViewerText
            .position(2, of: 5, bundle: vietnamese, locale: Locale(identifier: "vi")) == "2 / 5")
        for button in TerminalImageViewerText.Button.allCases {
            #expect(!button.title(bundle: vietnamese).hasPrefix("terminal."))
        }
    }
}
