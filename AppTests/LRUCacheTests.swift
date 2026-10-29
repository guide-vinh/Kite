@testable import Kite
import Testing

struct LRUCacheTests {
    @Test func missThenHit() {
        var cache = LRUCache<String, Int>(capacity: 2)
        #expect(cache.value(for: "a") == nil)
        cache.insert(1, for: "a")
        #expect(cache.value(for: "a") == 1)
        #expect(cache.peek("a") == 1)
        #expect(cache.count == 1)
    }

    @Test func evictsTheLeastRecentlyUsedEntryAtTheLimit() {
        var cache = LRUCache<String, Int>(capacity: 2)
        cache.insert(1, for: "a")
        cache.insert(2, for: "b")
        _ = cache.value(for: "a") // "b" is now the least recently used.
        cache.insert(3, for: "c")
        #expect(cache.count == 2)
        #expect(cache.peek("a") == 1)
        #expect(cache.peek("b") == nil)
        #expect(cache.peek("c") == 3)
    }

    @Test func peekDoesNotChangeRecency() {
        var cache = LRUCache<String, Int>(capacity: 2)
        cache.insert(1, for: "a")
        cache.insert(2, for: "b")
        _ = cache.peek("a") // Not a use: "a" stays the least recently used.
        cache.insert(3, for: "c")
        #expect(cache.peek("a") == nil)
        #expect(cache.peek("b") == 2)
    }

    @Test func replacingAKeyDoesNotEvict() {
        var cache = LRUCache<String, Int>(capacity: 2)
        cache.insert(1, for: "a")
        cache.insert(2, for: "b")
        cache.insert(10, for: "a")
        #expect(cache.count == 2)
        #expect(cache.peek("a") == 10)
        #expect(cache.peek("b") == 2)
    }

    @Test func capacityIsAtLeastOne() {
        var cache = LRUCache<String, Int>(capacity: 0)
        cache.insert(1, for: "a")
        cache.insert(2, for: "b")
        #expect(cache.capacity == 1)
        #expect(cache.count == 1)
        #expect(cache.peek("b") == 2)
    }
}
