import Foundation
@testable import Kite
import Testing

/// The "open documents" Apple event Kite answers itself (`KiteAppDelegate`, ADR 2026-12-04-document-types): its file
/// URLs in order, from a list or a single item.
struct OpenDocumentsEventTests {
    private let notes = URL(filePath: "/Developer/harbor/docs/notes.md", directoryHint: .notDirectory)
    private let config = URL(filePath: "/Developer/meadow/dự án/config.json", directoryHint: .notDirectory)

    private func event(directObject: NSAppleEventDescriptor?) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor.appleEvent(
            withEventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEOpenDocuments),
            targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        if let directObject {
            event.setParam(directObject, forKeyword: AEKeyword(keyDirectObject))
        }
        return event
    }

    @Test func aListGivesEveryFileInOrder() {
        let list = NSAppleEventDescriptor.list()
        list.insert(NSAppleEventDescriptor(fileURL: notes), at: 1)
        list.insert(NSAppleEventDescriptor(fileURL: config), at: 2)
        let urls = OpenDocumentsEvent.fileURLs(in: event(directObject: list))
        #expect(urls.map(\.path) == [notes.path, config.path])
    }

    @Test func aSingleItemGivesItsFile() {
        let urls = OpenDocumentsEvent.fileURLs(in: event(directObject: NSAppleEventDescriptor(fileURL: notes)))
        #expect(urls.map(\.path) == [notes.path])
    }

    @Test func noDirectObjectGivesNothing() {
        #expect(OpenDocumentsEvent.fileURLs(in: event(directObject: nil)).isEmpty)
    }

    @Test func anItemThatIsNoFileIsSkipped() {
        let list = NSAppleEventDescriptor.list()
        list.insert(NSAppleEventDescriptor(int32: 7), at: 1)
        list.insert(NSAppleEventDescriptor(fileURL: config), at: 2)
        #expect(OpenDocumentsEvent.fileURLs(in: event(directObject: list)).map(\.path) == [config.path])
    }
}
