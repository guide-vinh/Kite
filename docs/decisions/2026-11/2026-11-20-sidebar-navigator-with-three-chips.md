# Sidebar navigator with three chips (S47; PO-approved design and test change)
- **Date:** 2026-11-20
- **Author:** S47; PO-approved design and test change

- **PO-approved: in the compact navigator row the chips that are not selected show only their glyph and badge.**
  Their label stays in the help tag and in VoiceOver. The selected chip keeps its glyph and label. The regular row
  stays wherever it fits. Reason: measured with `SidebarNavigatorFitTests`, three labelled chips need 273 pt at
  Medium, while the sidebar is 260 pt by default and 220 pt at its minimum. The regular row does not fit at any text
  size.
- **PO-approved test change:** `mediumKeepsTheRegularRow` becomes "Medium keeps the regular row at the widest
  sidebar, otherwise the compact row; every chip stays whole". `chipsFitTheSidebar` is unchanged. The full render
  matrix of S47 checks the navigator at every text size, in EN and VI, light and dark.
