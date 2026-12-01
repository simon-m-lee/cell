# Mitose UI hook (for `HowTo-Mitose.md`)

A paragraph upstream can paste into `HowTo-Mitose.md` after the Demo is
accepted (their §6), plus one autonomous-mode bullet (their §15). This
package does not apply the hook itself.

---

After the Demo is accepted: if the presentation guide
`HowTo-Mitose-A2ui.md` is not available, continue. If no BRD requirement
was classified presentation, continue. Otherwise follow
`A2UI-SURFACE-AI-Generator.md` and write the three presentation files
(`<stem>-A2UI-CATALOG.md`, `<stem>-a2ui_surface.dart`,
`<stem>-SURFACE.json`). Do not add Flutter imports to
`<stem>-Demo.dart` or `<stem>-test.dart`; the logic demo stays pure
Dart. Do not mark presentation rows Verified unless a Flutter test that
pumps the emitted messages was executed. The seam sentence stays
unchanged: The instruction decides, the chain assembles, the observer glues. No Tissue writes in the instruction. `Cell.observe` is the only glue.

Autonomous mode: classify presentation sentences once and tag the
record `[AI DECIDED — autonomous]`. The UI guide is optional; if
Flutter is not executed, mark the row Blocked `flutter not executed`,
not Failed, and not Verified.
