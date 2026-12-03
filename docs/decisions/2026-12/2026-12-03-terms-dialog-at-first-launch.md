# Kite asks for its Terms & Conditions at launch, before any project window
- **Date:** 2026-12-03
- **Author:** PO (requirement, 2026-12-03, ships in 0.1.8) and Supervisor (design, brief TERMS); recorded by the TERMS
  Peer. The PO approves the text before merge.

- **Context:** The PO asked for a Terms & Conditions dialog the user must accept (brief TERMS). Kite runs AI coding
  agents in the user's shell with the user's permissions; the user should acknowledge that, the MIT "as is" licence and
  the update check (the only network access, DECISIONS N1) before using it.
- **Decision:** The text lives in `App/Resources/Terms.xcstrings` (English and Vietnamese, `TermsText`) and in
  `TERMS.md` at the repository root (English, same content). `TermsVersion.current` (1) is the shipped version;
  `AppSettings.acceptedTermsVersion` (`terms.acceptedVersion`, default 0) the accepted one. While it is lower,
  `TermsViewModel.needsAcceptance` is true and the Welcome window, which always opens first, shows `TermsDialog` as a
  sheet that cannot be dismissed (`TermsLaunchDialog`): the full text in a scrolling box, Quit Kite (Esc, quits and
  stores nothing) and Accept (Return, enabled at once, no checkbox, no forced scroll; stores the current version).
  Until then nothing else appears: `RootView` waits (`waitUntilAccepted()`) before the launch restore, folders and
  files from the Dock or `open -a` wait the same way, `ProjectWindowRouter.isOpenAllowed` queues every project open
  (`placeFromSystem`, `ProjectWindowPresenter.present`; `heldOpens`, opened after Accept, forgotten on Quit Kite), and `CoordinatorIntroViewModel` ignores triggers
  (`isAllowed`). Bumping `TermsVersion.current` asks every user once more; existing installs updating to 0.1.8 see it
  once. Kite → Terms & Conditions… (`TermsCommands`, after Check for Updates…, no shortcut, disabled while the launch
  dialog shows) opens the same text read-only in a `Window` scene with Close (`TermsWindowContent`), not restored at
  the next launch (`NonRestorableWindowMarker`) and not listed in the Window menu. Test seam: under `KITE_UNDER_TEST`
  the terms are not required (nothing written); the live-check harness passes `-terms.acceptedVersion <JSON 1000000>`
  in the argument domain on every launch (`TermsPreAcceptance`, `LaunchArguments.build(acceptsTerms:)`, UX1's
  `ToolArguments.termsAccepted`), as does `scripts/measure-idle.sh`; a check of the dialog itself leaves it out.
- **Alternatives considered:** An app-modal window (`NSApp.runModal`) before the Welcome window: a nested run loop at
  launch, harder to test and to render; the Welcome window's sheet blocks that window and the gates above hold the
  rest. A checkbox or a forced scroll before Accept: not needed (brief). A "View on GitHub" link: no network.
  A defaults write in the harness: the harness never writes the copy's defaults for this; a launch argument is per
  launch.
- **Consequences:** Every user sees the dialog once at the first launch of 0.1.8. A folder opened while it shows (menu,
  Finder, Dock, `open -a`) opens after Accept (Supervisor review); Settings (⌘,) still opens. Any new path that opens
  a window at launch must go through the router or wait in `TermsViewModel.waitUntilAccepted()`. Changing the text in
  substance means bumping `TermsVersion.current` and updating both the catalog and `TERMS.md`.
