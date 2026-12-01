---
name: cell-tissue-memory
description: >-
  Choose the correct package:cell_tissue_memory API for persisting a
  governed Tissue collection or scalar to a MemoryStore and generate code
  that compiles against the live API. Use when a requirement mentions
  durable collections, snapshot hydration, optimistic concurrency for
  TissueList/TissueSet/TissueQueue/TissueValue/TissueMap, or deciding
  between MemoryTissue.open, openList, openSet, openQueue,
  MemoryTissueValue, MemoryTissueMap, and remember/rememberList.
---

# Tissue-memory API chooser — package:cell_tissue_memory (Mitosis memory layer)

Install: `dart run skills@ get cell_tissue_memory`

## Workflow

1. Map the requirement sentence to a first API with the table in
   `references/api_chooser.md`.
2. Read that row — the **When to use**, **When NOT to use**, and
   **Live signature** columns are generated from the
   `### AI Agent Guide` doc blocks in the package source and cannot
   drift from the code.
3. Copy the example named in the row and adapt it. Compile-check under
   `dart analyze` before finishing.
4. Verify the package version in the consumer's `pubspec.lock` matches
   the pin in the row (cell_tissue_memory 0.1.x).

## Hard rules

- The tissue stays the source of truth: the caller keeps its own
  typed tissue reference — the wrapper exposes no handle back to it
  concrete governed collection the caller passed in, and hydration
  replaces its contents through the tissue's own governance gates.
- Never write the tissue from the memory layer. Mutations come from the
  graph; the wrapper only projects snapshots and schedules writes per
  the `MemoryStrategy`.
- A restored snapshot must pass the tissue's governance: a rejected
  restore is a conflict, not a silent skip.
- Writes run through the same compare-and-swap, conflict-policy, and
  retry machinery as `MemoryCell`.
- Prefer `openList` / `openSet` / `openQueue` for collections,
  `MemoryTissueValue` for a scalar `TissueValue`, and `MemoryTissueMap`
  for a keyed `TissueMap`. Use `remember` variants only when mutations
  must persist automatically.
- Do not invent codecs: reuse `JsonListMemoryCodec` / the codec named in
  the WalkThrough, and never serialize a custom object with
  `toString()`.

## BRD sentence → first API

| BRD sentence | First API | Do NOT |
|---|---|---|
| "survive a restart" for a collection | `MemoryTissue.openList` | hand-roll `store.read` in the widget |
| "mutations persist automatically" | `rememberList` | attach a second observer |
| scalar reserve that must hydrate | `MemoryTissueValue` | `MemoryTissue.open` on a `TissueValue` |
| keyed book that must hydrate | `MemoryTissueMap` | drop keys into a list codec |
| custom open configuration | `MemoryTissue.open` with `MemoryRecord` | invent a second store type |
