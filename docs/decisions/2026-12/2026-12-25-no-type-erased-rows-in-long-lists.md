# No type-erased rows in long lists, and no timing exceptions for the tree rows
- **Date:** 2026-12-25
- **Author:** Supervisor (PO: "fix xong hết rồi release")

- **Context:** one new file in a Files tree of about 500 rows kept the main thread busy for 0.3 to 0.43 s, in SwiftUI's
  `OutlineListCoordinator.diffRows`. `FirstClickChrome` chose by `if #available` in a view builder, which wraps the
  content in an `AnyView`; a `List` with type-erased rows walks every row on each change. A synthetic list of 500 rows
  needed 123 to 132 ms per new row with it and 21 to 23 ms without.
- **Decision:** a modifier used on list rows picks by OS version with plain `return`s, never in a view builder. The tree
  publishes its rows only when they differ. This ends the exceptions of
  `2026-12-25-two-tree-timing-rows-may-fail-on-the-0-1-20-candidate.md`: `a1-plain` and `a5-busy` must pass again.
- **Alternatives considered:** an own `NSTableView` for the tree (large, and every tree behaviour would need a new check).
- **Consequences:** `FileTreeUpdateCostTests` fails when the chrome is type-erased again.
