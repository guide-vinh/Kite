# A link to a folder opens as a folder in the Files tree, unless it points at its own folder or above
- **Date:** 2026-12-09
- **Author:** FIXBASICS Peer, under the Supervisor's brief (PO full authority 2026-11-24); recorded by the Peer

- **Context:** BASICS2 bug 5: a link to a folder showed the link symbol and could not be opened (FR-TREE-05 kept every
  link closed to avoid loops).
- **Decision:** `FileNode.isExpandable` is true for a directory or a link to one, except
  `isLinkToItsOwnFolder` (`FileManagerDirectoryLister.linkHoldsItself`: the resolved target is the link's folder or
  one above). `FileTypeSymbol` shows a link to a folder as a folder.
- **Alternatives considered:** Keeping every link closed (the bug). Refusing links whose target is outside the project:
  the tree only lists, file operations keep their own containment check (FR-TREE-19).
- **Consequences:** A chain of links that leads back only through each other opens one level per click, as in Finder;
  nothing in the tree recurses on its own. The folder watcher does not see changes inside a target outside the
  project until the folder is listed again.
