# A2UI-SURFACE-AI-Generator.md

The filling procedure for the three Mitose presentation files. Read it
only after `HowTo-Mitose-A2ui.md` classified the sentences.

## Steps

1. Read the WalkThrough cell names. Refuse names that are not there.
2. Build the plan from the placement table in `HowTo-Mitose-A2ui.md` §5.
3. Prefer `MitoseA2ui.messagesFor` / `catalogMarkdown` /
   `surfaceLibrary` when the package resolves.
4. If the package cannot be resolved, copy the counter template and
   substitute only plan fields. Do not redesign the JSON.
5. Write the three files. Stop. Do not open `<stem>-Demo.dart`.

## The template

Open `test/mitose_fixture/counter-SURFACE.json`. That file is the
checked-in output of `MitoseA2ui.messagesFor(counterPlan)`; the
deep-equal test is the only copy of the JSON that matters. Copy its
shape, substitute plan fields only, and do not invent new keys.

## Bans

- `cellId`, `field`, `titleField`, `subtitleField`, and `payload` are
  quoted literals, never data bindings like `${/user/name}`.
- The seam is quoted in `HowTo-Mitose-A2ui.md` §4:
  > The instruction decides, the chain assembles, the observer glues. No Tissue writes in the instruction. `Cell.observe` is the only glue.
  The generated library contains no policy calls.
- Never add Flutter imports to `<stem>-Demo.dart` or
  `<stem>-test.dart`; they stay pure Dart.
- The generated library defines only `surfaceMessages()` and
  `processorFor(CellRegistry)`. No `main`, no `Cell.state`, no
  `Cell.ingress`, no `Cell.observe`, no `txApply`.
- Do not put the counter rule in a button.
