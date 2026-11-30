# HowTo-Recording

**Recording the Echo Home GIF — the real demo, frame by frame.**
*A guide for human maintainers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

The animated GIF on the package README (`doc/demo/echo_home.gif`) is a
capture of the **real** demo — the real membrane, gates, ledger, and
replay — not a mockup. No screen recorder is involved.

- **Part I — Human Guide.** How the capture works, the recording-mode
  marker, the drift gate, where the files live.
- **Part II — AI Coding Agent Decision Tree.** Procedures and a
  checklist for AI agents asked to re-record or touch the timeline.

---

# Part I — Human Guide

## Capture

From `packages/cell_skin/example`:

```bash
flutter test tool/gif/capture_gif.dart --dart-define=DEMO_RECORDING=true
```

The tool (`example/tool/gif/capture_gif.dart`) boots `MockScenario`
inside the flutter_test rasterizer, then loops:

1. sleeps 125 ms of **real** wall-clock time (the scripted agent
   advances on real timers),
2. pumps the UI with a 125 ms **test-clock** step so the demo's own
   animations (`AnimatedSwitcher` card rolls, the door's shake and red
   flash) complete instead of freezing mid-transition,
3. captures the rendered `RepaintBoundary` at 1280×800 and keeps a
   640×400 copy,
4. once the timeline finishes, runs the real `verifyAndReplay()`
   overlay and keeps capturing until its "0 divergences" state is on
   screen for ~1.2 s,
5. encodes every frame as `../doc/demo/echo_home.gif` (looping) with
   `package:image`.

The capture loads the real UI font (Segoe UI on Windows) and the
Material icon font, so text in the GIF is legible — the test rasterizer
would otherwise render every glyph as a solid block.

The tool asserts, before writing, that the captured run really
happened: a zero-divergence replay and exactly one door denial.

## Frame rate and size

Wall-clock capture runs at ~8 fps (125 ms per tick). The GIF is
640×400, loops forever, and is typically a few megabytes. The embedded
README image is a single file with no external tooling.

## Recording mode marker

`--dart-define=DEMO_RECORDING=true` switches on the demo's 15fps
storyboard marker (`Frame N/300 · <beat>`) in the status strip, driven
from the `DemoTimeline` storyboard in
`example/lib/state/demo_state.dart`.

## Drift gate

`example/test/timeline_test.dart` pins the storyboard arithmetic: 300
frames at 15fps, beat boundaries, and the agent's pause unit. If the
scripted timeline changes, that test fails until the GIF is
re-recorded and the storyboard is updated in the same change.

## Where the GIF lives

- `packages/cell_skin/doc/demo/echo_home.gif` — the asset the README
  embeds via `![Echo Home — the live demo](doc/demo/echo_home.gif)`.
- `packages/cell_skin/example/tool/gif/capture_gif.dart` — the
  recorder; it is a maintainer tool, not part of the demo's unit
  suite, so `flutter test` does not re-record the GIF on every run.

## Common patterns

- **Re-record only when the storyboard changed.** The drift gate names
  the arithmetic; a red gate usually means "re-record", not "fix the
  test".
- **Capture on the machine with the real fonts.** Text legibility is
  part of the asset's contract.
- **Commit the GIF and the storyboard update together.** The README
  image must match the timeline it claims to show.

## Anti-patterns

❌ **Editing the GIF by hand.** It is a capture of a real run; the
tool's assertions exist to keep it honest.
❌ **Loosening the drift gate to pass.** The 300-frame arithmetic is
the storyboard contract.
❌ **Recording without `DEMO_RECORDING=true`.** The marker is missing
and the capture is not the documented one.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Procedures for AI prompt agents that touch the demo timeline or the
GIF asset. ✅ = post-condition, ⚠️ = failure mode, ❌ = prohibition.

## Decision tree

1. **Timeline changed?** → update `example/lib/state/demo_state.dart`,
   the storyboard arithmetic in the same change, then re-record
   (Procedure A).
2. **README needs a refreshed image?** → re-record; never hand-edit
   the GIF (Procedure A).
3. **GIF bytes changed without a timeline change?** → stop — that is
   drift, not an update.
4. **A test touches `timeline_test.dart`?** → it pins arithmetic; a
   change there means the storyboard changed.

## Procedure A: Re-record the GIF

1. Make the timeline change in `demo_state.dart`.
2. Update the drift gate arithmetic in
   `example/test/timeline_test.dart` in the same change.
3. Run:

```bash
cd packages/cell_skin/example
flutter test tool/gif/capture_gif.dart --dart-define=DEMO_RECORDING=true
```

4. Verify the tool's own asserts passed (zero-divergence replay,
   exactly one door denial).
5. Commit `doc/demo/echo_home.gif` together with the storyboard and
   gate changes.

✅ Post-conditions: the capture ran the real `verifyAndReplay()`
overlay; the marker shows in the frames; `timeline_test.dart` is
green; GIF + storyboard + gate moved in one change.

⚠️ Failure modes: a missing marker means the define was not passed; a
red drift gate means the arithmetic is stale; a blurry GIF means the
font-loading path was skipped.

❌ Prohibitions: no hand-editing frames; no disabling the tool's
asserts; no committing the GIF without its storyboard.

## Verification checklist

✅ `--dart-define=DEMO_RECORDING=true` was passed.
✅ The tool's zero-divergence and single-denial asserts passed.
✅ `flutter test example/test/timeline_test.dart` is green.
✅ The GIF, storyboard, and drift gate are committed together.

## See also

- `example/lib/state/demo_state.dart` — the `DemoTimeline` storyboard.
- `example/test/timeline_test.dart` — the drift gate.
- `DEMO_GUIDE.md` — the scripted demo walkthrough the GIF shows.
