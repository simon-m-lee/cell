# HowTo-Mitose-A2ui.md

## 1. Status

**Optional.** The Mitose pipeline (HowTo-Mitose.md v2.2) does not require
this file. If it is not in front of the agent, the pipeline proceeds
without it. Package API is `cell_flutter_a2ui` 0.0.4. If a live
signature disagrees with this guide, the installed package wins and the
agent records the deviation. Do not invent an API from memory.

## 2. When to run

After Demo acceptance, and never before the WalkThrough has named the
cells. The three layer HowTos run first; this guide only classifies the
sentences that remain.

## 3. When not to run

- The BRD has no presentation sentences.
- The requirement is a pixel-perfect, custom, or animated screen — that
  is a Recommendation for hand-written `cell_flutter` code, not this
  emitter.
- The policy has no cell yet; a presentation sentence whose noun has no
  cell is Blocked, not an excuse to create one.

## 4. Seam

> The instruction decides, the chain assembles, the observer glues. No Tissue writes in the instruction. `Cell.observe` is the only glue.

Applied to widgets:

- `CellButton` emits a payload the WalkThrough already named. It does
  not increment a counter.
- `CellTextField` writes the string cell the WalkThrough already named.
  It does not validate.
- `CellList` does not add or remove tissue elements.
- The generated Dart library does not call `TissueList.add`, `txApply`,
  or `Cell.observe`.

If the only way to make a button "work" on screen is to put the rule in
the widget, the UI row is Blocked and the rule stays in the Demo. A test
is allowed an observer because the test **is** the harness.

## 5. Placement table

| The sentence is about | Lands | Emitter may write |
|---|---|---|
| A decision, a limit, a transition, "when X then book Y" | Cell / Flow / Tissue, already placed | Nothing |
| Showing a whole cell value | Presentation | `CellValue` |
| Showing one key of a map cell | Presentation | `CellValue` or `CellText` with `field` |
| Showing text around a value | Presentation | `CellText` |
| The operator typing into a named string cell | Presentation | `CellTextField` |
| The operator sending a named command | Presentation | `CellButton` with that payload |
| Showing every element of a named `TissueList` | Presentation | `CellList` with `titleField` / `subtitleField` only if the WalkThrough said the element is a map with those keys |
| Showing an async cell while it loads | Presentation | `CellAsync` |
| A custom row, a pixel-perfect layout, animation | Not this emitter | Recommendation: hand-written `cell_flutter`. No component emitted |
| "Also put this cell in the surface data model" | Host adapter | A snippet in the catalog markdown, `cellToModel` only, unless the cell is a scalar and the sentence says the model is edited by the user |

Ambiguous sentences ("the desk sees the bag") are logic if a book or a
decision is involved, presentation only if the WalkThrough already has
the cell and the new words are just "show it". Record the choice in
`<stem>-COMPREHENSION.md` as `UI-1`, tagged
`[AI DECIDED — autonomous]` in autonomous mode. Do not reclassify a
sentence the three layer HowTos already placed as a Tissue write.

## 6. Plan fields

`MitoseCellRef`: `id` (WalkThrough name; literal, non-empty, no
whitespace), `kind` (`value`, `ingress`, `tissueList`, `asyncValue`).

`MitoseComponentSpec`: `id` (unique surface component id), `component`
(one of `CellValue`, `CellText`, `CellButton`, `CellTextField`,
`CellList`, `CellAsync`), `cellId` (from the plan's cells), and the
optional literals `field`, `titleField`, `subtitleField`, `label`,
`payload`, `prefix`, `suffix`, `empty`, `requirementId`.

Grep-able kind bans, enforced by `MitoseA2ui.messagesFor`:

- `CellButton` requires kind `ingress`.
- `CellTextField` requires kind `value`.
- `CellList` requires kind `tissueList`.
- `CellAsync` requires kind `asyncValue`.
- `CellValue` / `CellText` cannot display an `ingress` or `tissueList`.
- `field` only on `CellValue` / `CellText`; `payload` only on
  `CellButton`.
- `component` is one of the six built-ins; `Column` is added by the
  emitter and is never a plan component.

`cellId`, `field`, `titleField`, `subtitleField`, and `payload` are
literals. Never emit `${/user/name}` as a cell id. Dynamic display
chrome (`prefix`, `label`, `empty`) may be plain strings. The adapter,
if emitted at all, is host code in the catalog markdown as a snippet,
not a component in the message list.

## 7. Files written

Never overwrite an existing file; use a new version in the name, the
pipeline's rule.

| File | Role |
|---|---|
| `<stem>-A2UI-CATALOG.md` | Human catalog: which BRD ids became which components, and which were Blocked |
| `<stem>-a2ui_surface.dart` | Library: `processorFor(CellRegistry)` and `surfaceMessages()`. No `main`, no policy |
| `<stem>-SURFACE.json` | The message list only, so a reviewer can read it without Dart |

`<stem>-Demo.dart`, `<stem>-test.dart`, and the ledger stay owned by the
existing generators. This guide never edits them and never adds Flutter
imports to them.

## 8. Ledger

A presentation requirement id is Verified only when a Flutter test that
pumps the emitted messages has been executed and its `expect` passed.
Reading the generated Dart is not Verified. If Flutter is not installed,
the row is Blocked `flutter not executed` — not Failed, and not
Verified. Logic rows stay on `<stem>-test.dart`; do not move a logic
`expect` into a widget test to make one file.

## 9. Autonomous

Classify once, tag `[AI DECIDED — autonomous]`, do not block the logic
demo on Flutter, and mark the row Blocked if Flutter was not executed.
The logic demo and `dart test` stay the pipeline's gate; a UI Blocked
row does not fail them.

## 10. Worked pointer

The fixture `counter` in `test/mitose_fixture` is the shape. Do not add
a second shape.
