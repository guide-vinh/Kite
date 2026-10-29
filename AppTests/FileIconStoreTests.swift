import AppKit
@testable import Kite
import Testing

@MainActor
struct FileIconStoreTests {
    private let swift = FileIconKey.type("swift")
    private let markdown = FileIconKey.type("md")
    private let yaml = FileIconKey.type("yml")

    @Test func missLoadsOnceThenHitsTheCache() async {
        let provider = FakeFileIconProvider()
        let store = FileIconStore(provider: provider, capacity: 4)
        #expect(store.image(for: swift) == nil)

        await store.load(swift)
        #expect(store.image(for: swift) != nil)
        await store.load(swift) // Hit: no second lookup.

        #expect(await provider.requests == [swift])
        #expect(store.cachedCount == 1)
    }

    @Test func evictsTheLeastRecentlyUsedIconAtTheLimit() async {
        let provider = FakeFileIconProvider()
        let store = FileIconStore(provider: provider, capacity: 2)
        await store.load(swift)
        await store.load(markdown)
        await store.load(swift) // Use: markdown is now the least recently used.
        await store.load(yaml)

        #expect(store.cachedCount == 2)
        #expect(store.image(for: markdown) == nil)
        #expect(store.image(for: swift) != nil)
        #expect(store.image(for: yaml) != nil)
        await store.load(markdown) // Evicted, so looked up again.
        #expect(await provider.requests == [swift, markdown, yaml, markdown])
    }

    @Test func lookupRunsOffTheMainThreadAndNeverBlocksIt() async {
        let provider = FakeFileIconProvider()
        await provider.hold()
        let store = FileIconStore(provider: provider)
        let loading = Task { await store.load(swift) }

        // The main actor keeps running while the lookup is suspended in the provider.
        #expect(await Poll.until { await provider.heldCount == 1 })
        #expect(store.isLoading(swift))
        #expect(store.image(for: swift) == nil)
        await store.load(swift) // A second request while loading does not start another lookup.

        await provider.release()
        await loading.value
        #expect(store.image(for: swift) != nil)
        #expect(!store.isLoading(swift))
        #expect(await provider.requests == [swift])
        #expect(await provider.ranOnMainThread == [false])
    }

    @Test func arrivingIconBumpsTheRevisionButAHitDoesNot() async {
        let store = FileIconStore(provider: FakeFileIconProvider())
        await store.load(swift)
        #expect(store.revision == 1)
        await store.load(swift)
        #expect(store.revision == 1)
    }
}
