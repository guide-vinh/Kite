import CoreKit
import Foundation
@testable import Kite
import Testing

/// `ProjectIconStore` over a fake provider: lookups once per project, a folder without an icon remembered, a refresh on
/// open, debounced lookups on file events, the setting, and the main actor never waiting on the disk.
@MainActor
struct ProjectIconStoreTests {
    private let lantern = URL(filePath: "/Projects/lantern", directoryHint: .isDirectory)
    private let harbor = URL(filePath: "/Projects/harbor", directoryHint: .isDirectory)
    private let event = FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true)

    private func provider(changes: Bool = true) -> FakeProjectIconProvider {
        let icon = FakeProjectIconProvider.icon(red: 0.2, green: 0.5, blue: 0.9, at: lantern)
        return FakeProjectIconProvider(icons: [lantern: icon].compactMapValues { $0 }, changes: changes)
    }

    /// The fit is measured once when the icon arrives (VIRAIL): the fake's opaque square fills its avatar.
    @Test func anArrivedIconCarriesItsFit() async {
        let store = ProjectIconStore(provider: provider(), isEnabled: true)
        await store.load(lantern)
        #expect(store.fit(for: lantern) == .fill)
        #expect(store.fit(for: harbor) == .inset)
    }

    @Test func loadsOnceAndRemembersAFolderWithoutAnIcon() async {
        let provider = provider()
        let store = ProjectIconStore(provider: provider, isEnabled: true)
        #expect(store.icon(for: lantern) == nil)
        await store.load(lantern)
        await store.load(harbor)
        #expect(store.icon(for: lantern) != nil)
        #expect(store.icon(for: harbor) == nil)
        await store.load(lantern)
        await store.load(harbor)
        #expect(await provider.requests == [lantern, harbor])
    }

    @Test func refreshLooksUpAgainAndKeepsTheOldIconMeanwhile() async throws {
        let provider = provider()
        let store = ProjectIconStore(provider: provider, isEnabled: true)
        await store.load(lantern)
        let old = try #require(store.icon(for: lantern))
        await provider.hold()
        let refreshing = Task { await store.refresh(lantern) }
        #expect(await Poll.until { await provider.heldCount == 1 })
        #expect(store.isLoading(lantern))
        #expect(store.icon(for: lantern) == old) // The main actor runs on; the icon stays until the new one.
        await provider.setIcon(nil, for: lantern)
        await provider.release()
        await refreshing.value
        #expect(store.icon(for: lantern) == nil)
        #expect(await provider.requests == [lantern, lantern])
    }

    @Test func fileEventsLookUpAgainOnceAfterTheDebounce() async {
        let provider = provider()
        let sleeper = FakeSleeper()
        let store = ProjectIconStore(
            provider: provider, isEnabled: true, debounce: .seconds(1), sleep: { try await sleeper.sleep($0) }
        )
        await store.load(harbor)
        let first = store.handle(event, root: harbor)
        let second = store.handle(event, root: harbor)
        #expect(await Poll.until { await sleeper.pendingCount >= 1 })
        await provider.setIcon(FakeProjectIconProvider.icon(red: 0.9, green: 0.3, blue: 0.2, at: harbor), for: harbor)
        await sleeper.advance()
        await first?.value
        await second?.value
        #expect(store.icon(for: harbor) != nil)
        #expect(await provider.requests == [harbor, harbor])
        #expect(await sleeper.durations.allSatisfy { $0 == .seconds(1) })
    }

    @Test func eventsAwayFromTheIconPlacesLookNothingUp() async {
        let provider = provider(changes: false)
        let store = ProjectIconStore(provider: provider, isEnabled: true)
        #expect(store.handle(event, root: lantern) == nil)
        #expect(await provider.requests.isEmpty)
    }

    @Test func offShowsTheInitialsAndLooksNothingUpUntilOnAgain() async {
        let provider = provider()
        let store = ProjectIconStore(provider: provider, isEnabled: true)
        await store.load(lantern)
        store.setEnabled(false)
        #expect(store.icon(for: lantern) == nil)
        await store.load(lantern)
        await store.refresh(lantern)
        #expect(store.handle(event, root: lantern) == nil)
        #expect(await provider.requests == [lantern])
        store.setEnabled(true)
        await store.load(lantern)
        #expect(store.icon(for: lantern) != nil)
        #expect(await provider.requests == [lantern, lantern])
    }

    @Test func theCacheIsBounded() async {
        let provider = provider()
        let store = ProjectIconStore(provider: provider, isEnabled: true, capacity: 1)
        await store.load(lantern)
        await store.load(harbor)
        await store.load(lantern)
        #expect(await provider.requests == [lantern, harbor, lantern])
    }
}
