import CoreKit
import Foundation
@testable import Kite
import Testing

/// `ChatImageStore` and its LRU: thumbnails decode once, the cache stays under its byte cap, evicted thumbnails are
/// forgotten, failures show as unavailable.
@MainActor
struct ChatImageStoreTests {
    private static func ref(_ offset: Int) -> ChatImageRef {
        ChatImageRef(
            location: ChatContentRef(lineOffset: offset, lineLength: 1, blockPath: [0]), mediaType: "image/png",
            byteCount: 10, pixelWidth: 10, pixelHeight: 10
        )
    }

    /// A store whose transcript images are `side` × `side` (the fake decoder sizes by byte count).
    private static func store(capacity: Int, side: Int = 10) -> ChatImageStore {
        let store = ChatImageStore(
            decoder: FakeImageDataDecoder(), files: FakeImageFileLoader(), capacity: capacity, maxPixelSize: 640
        )
        store.readImage = { ref throws(ChatTranscriptError) in
            guard ref.location.lineOffset >= 0 else {
                throw .contentUnavailable
            }
            return Data(repeating: 1, count: side)
        }
        return store
    }

    @Test func aThumbnailDecodesOnceAndStaysCached() async {
        let store = Self.store(capacity: 10000)
        await store.load(.transcript(Self.ref(1)))?.value
        #expect(store.load(.transcript(Self.ref(1))) == nil, "already shown: nothing to decode")
        guard case .loaded = store.state(of: .transcript(Self.ref(1))) else {
            Issue.record("not loaded")
            return
        }
    }

    @Test func theCacheEvictsTheLeastRecentlyUsedOverItsCap() async {
        // Each 10 × 10 thumbnail costs at least 400 bytes: two fit in 1000, a third evicts the oldest.
        let store = Self.store(capacity: 1000)
        for offset in 1 ... 3 {
            await store.load(.transcript(Self.ref(offset)))?.value
        }
        #expect(store.state(of: .transcript(Self.ref(1))) == nil, "evicted and forgotten")
        #expect(store.state(of: .transcript(Self.ref(3))) != nil)
        #expect(store.cachedBytes <= 1000)
        await store.load(.transcript(Self.ref(1)))?.value
        #expect(store.state(of: .transcript(Self.ref(2))) == nil, "loading 1 again evicts 2, now the oldest")
    }

    @Test func aFailedReadIsUnavailable() async {
        let store = Self.store(capacity: 10000)
        await store.load(.transcript(Self.ref(-1)))?.value
        #expect(store.state(of: .transcript(Self.ref(-1))) == .unavailable)
        await store.load(.file(URL(filePath: "/work/demo/none.png")))?.value
        #expect(store.state(of: .file(URL(filePath: "/work/demo/none.png"))) == .unavailable)
    }

    @Test func removeAllForgetsEverything() async {
        let store = Self.store(capacity: 10000)
        await store.load(.transcript(Self.ref(1)))?.value
        store.removeAll()
        #expect(store.states.isEmpty)
        #expect(store.cachedBytes == 0)
    }

    @Test func theLRUOrderFollowsUse() {
        var lru = ChatImageLRU<Int, String>(capacity: 30)
        lru.insert("a", cost: 10, for: 1)
        lru.insert("b", cost: 10, for: 2)
        lru.insert("c", cost: 10, for: 3)
        #expect(lru.value(for: 1) == "a")
        #expect(lru.insert("d", cost: 10, for: 4) == [2], "2 is now the least recently used")
        #expect(lru.insert("huge", cost: 31, for: 5) == [5], "a value over the cap is not kept")
        #expect(lru.totalCost == 30)
        #expect(lru.count == 3)
    }
}
