## 0.1.2

- Rename the walk-through example to the canonical
  example/cell_tissue_memory.dart path and shorten the pubspec
  description into the 60-180 character range for the full 160-point
  pub.dev score.

## 0.1.1

- Add the walk-through example (example/memory_tissue_example.dart)
  for the full 160-point pub.dev score. The first 0.1.0 analysis ran
  before cell_tissue 3.0.1 existed, so this republish also lets the
  analyzer resolve the dependencies.

## 0.1.0

- Add `MemoryTissue` — durable persistence for governed collections
  (`TissueList`, `TissueSet`, `TissueQueue`) over a `MemoryStore`, with
  entity-aware hydration and optimistic concurrency.
- Add `MemoryTissueValue` and `MemoryTissueMap` for scalar and keyed
  tissue persistence.
- Every wrapper implements `MemoryCell`; `source` stays typed to the
  concrete tissue class.
