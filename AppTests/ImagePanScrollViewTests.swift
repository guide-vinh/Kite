import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// UX2-57: a zoomed image preview shows its scrollers and pans on drag; a fitted one shows neither. Hosted in a real
/// window, so AppKit tiles the scroll view as in the app.
@MainActor
struct ImagePanScrollViewTests {
    private static let windowSize = NSSize(width: 480, height: 360)

    private func host(zoomed: Bool) throws -> (window: NSWindow, scrollView: ImagePanScrollView) {
        let decoded = try DecodedImage(image: FakeImageFileLoader.image(width: 640, height: 400), fileSize: 48213)
        let model = ImagePreviewViewModel(url: URL(filePath: "/p/image.png"), image: decoded)
        if zoomed {
            model.actualSize()
            model.zoomIn(in: Self.windowSize)
        }
        let window = HostingWindowFactory.makeWindow(with: ImagePreviewView(image: model), size: Self.windowSize)
        window.layoutIfNeeded()
        let contentView = try #require(window.contentView)
        let scrollView = try #require(
            DiffHostedWindow.descendants(of: contentView).compactMap { $0 as? ImagePanScrollView }.first
        )
        scrollView.tile()
        return (window, scrollView)
    }

    private func drag(_ view: NSView, from start: NSPoint, to end: NSPoint) throws {
        let window = try #require(view.window)
        let steps: [(NSEvent.EventType, NSPoint)] = [
            (.leftMouseDown, start),
            (.leftMouseDragged, end),
            (.leftMouseUp, end),
        ]
        for (type, point) in steps {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            switch type {
            case .leftMouseDown: view.mouseDown(with: event)
            case .leftMouseDragged: view.mouseDragged(with: event)
            default: view.mouseUp(with: event)
            }
        }
    }

    @Test func aZoomedImageShowsBothScrollers() throws {
        let (window, scrollView) = try host(zoomed: true)
        defer { window.close() }
        #expect(scrollView.scrollerStyle == .legacy)
        #expect(scrollView.canPan)
        #expect(scrollView.horizontalScroller?.isHidden == false)
        #expect(scrollView.verticalScroller?.isHidden == false)
        let document = try #require(scrollView.documentView)
        #expect(document.frame.width > scrollView.contentView.bounds.width)
        // The knob is there to drag (`cacheDisplay` does not draw a scroller's knob, so renders show an empty track).
        let scroller = try #require(scrollView.horizontalScroller)
        #expect(scroller.isEnabled)
        #expect(scroller.knobProportion > 0 && scroller.knobProportion < 1)
        #expect(scroller.rect(for: .knob).width > 0)
        scrollView.scrollerStyle = .overlay // The system setting changing: the preview keeps its scrollers.
        #expect(scrollView.scrollerStyle == .legacy)
    }

    @Test func aFittedImageHasNothingToPan() throws {
        let (window, scrollView) = try host(zoomed: false)
        defer { window.close() }
        #expect(!scrollView.canPan)
        #expect(scrollView.horizontalScroller?.isHidden != false)
        #expect(scrollView.verticalScroller?.isHidden != false)
    }

    @Test func aDragPansTheImageWithThePointer() throws {
        let (window, scrollView) = try host(zoomed: true)
        defer { window.close() }
        let document = try #require(scrollView.documentView as? ImagePanDocumentView)
        let middle = scrollView.convert(NSPoint(x: scrollView.bounds.midX, y: scrollView.bounds.midY), to: nil)
        let inSuperview = try #require(scrollView.superview).convert(middle, from: nil)
        #expect(scrollView.hitTest(inSuperview) === document) // The image takes the drag, not the hosted SwiftUI.
        // Dragging the image up and to the left shows more of its bottom right (window y grows upwards).
        try drag(document, from: middle, to: NSPoint(x: middle.x - 40, y: middle.y + 30))
        #expect(scrollView.contentView.bounds.origin == NSPoint(x: 40, y: 30))
        scrollView.pan(by: CGSize(width: 1000, height: 1000)) // Clamped at the top left.
        #expect(scrollView.contentView.bounds.origin == .zero)
    }
}
