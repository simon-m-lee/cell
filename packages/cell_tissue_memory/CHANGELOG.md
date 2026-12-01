## 0.1.0

- Add `MemoryTissue` — durable persistence for governed collections
  (`TissueList`, `TissueSet`, `TissueQueue`) over a `MemoryStore`, with
  entity-aware hydration and optimistic concurrency.
- Add `MemoryTissueValue` and `MemoryTissueMap` for scalar and keyed
  tissue persistence.
- Every wrapper implements `MemoryCell`; `source` stays typed to the
  concrete tissue class.
