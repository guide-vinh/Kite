# Settings segmented controls expose their drawn segments to accessibility
- **Date:** 2026-12-14
- **Author:** Lead NEXT0118 (brief SEGAX2, item A3 of the 0.1.18 batch); recorded by Peer SEGAX2

- **Context:** hosted live run 48774083232 (basics2r a14, row S07): in Settings > Terminal, the accessibility frame of
  the cursor shape's "Bar" segment lay over the drawn "Underline", so a pointer click at Bar's accessibility frame
  stored "underline". `SettingsSegmentedControl` drew its own track (`SettingsSegmentedTrack`, items as wide as their
  titles) but gave assistive apps a native `Picker(.segmented)` through `accessibilityRepresentation`, which lays its
  segments out on its own. Two layouts of one control can only agree by accident.
- **Decision:** one layout. The drawn track is hidden from accessibility, and an overlay
  `SettingsSegmentedAccessibility` (NSViewRepresentable, `SettingsSegmentedAccessibilityView`, role AXRadioGroup,
  no hit testing) carries one `SettingsSegmentAccessibilityElement` (AXRadioButton) per option, whose frame is the drawn
  item's bounds (`anchorPreference`, `SettingsSegmentFramesKey`), whose label is the drawn title, whose value is 1/0
  and whose AXPress selects the option. Titles become `(Value) -> String`, since an AppKit element needs a string;
  the option enums resolve them with `LocalizedBundle` and the environment's locale, so EN and VI read the same text
  that is drawn. The keyboard stop around the control (`SettingsFocusStop`) keeps the control's label and the
  selected title as its value.
  The radio group itself is not labelled: it sits directly inside that focus stop, which already carries the label
  and the value and is where VoiceOver and the keyboard land; the label is a SwiftUI `Text` that an AppKit element
  cannot read, and passing a second, resolved string from each of the 9 call sites would duplicate the label (read
  twice by VoiceOver) for no gain in what is announced.
  Proof: `AppTests/SettingsSegmentedAccessibilityFrameTests` reads each radio button's frame through the
  accessibility API and clicks it (centre and both edges) through the window's event path; it carries no rendering
  trait, so it blocks the gate. The first version measured pixels, carried the rendering trait and was skipped by the
  gate's blocking step, so its control run (48780819164) passed on the defective code.
- **Alternatives considered:** keep the native picker and size its segments like the drawn ones (still two layouts;
  the native control's internal segment layout is not ours to pin). Draw with a native `NSSegmentedControl` (loses
  the Floating Glass look of spec §9). Label the radio group too (rejected above).
- **Consequences:** every Settings segmented control (Appearance x3, General, Chat layout, AI agents, Terminal cursor
  shape, new-tab folder, Option as Meta) gets its accessibility frames from its drawing. A new use passes a `String`
  title. Live row basics2r a14 S07 is the end-to-end check.
