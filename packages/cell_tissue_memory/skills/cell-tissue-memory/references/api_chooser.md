# api_chooser — package:cell_tissue_memory

Generated decision matrix for the tissue-memory layer. The authoritative
rows come from the `### AI Agent Guide` blocks in the package source;
this file mirrors them for the skill install.

| API | When to use | When NOT to use | Live signature |
|---|---|---|---|
| `MemoryTissue.open` | Custom `MemoryRecord` configuration for a governed collection | `openList` / `openSet` / `openQueue` cover the standard case | `MemoryTissue.open<E, C extends Tissue<E>>(C source, {required MemoryRecord<E> record, ...})` |
| `MemoryTissue.openList` | Persist a `TissueList` snapshot with hydration | Set, queue, or scalar persistence | `MemoryTissue.openList<E>(TissueList<E> source, {required MemoryRecord<List<E>> record, ...})` |
| `MemoryTissue.openSet` | Persist a `TissueSet` snapshot | List or queue persistence | `MemoryTissue.openSet<E>(TissueSet<E> source, {required MemoryRecord<Set<E>> record, ...})` |
| `MemoryTissue.openQueue` | Persist a `TissueQueue` snapshot | List or set persistence | `MemoryTissue.openQueue<E>(TissueQueue<E> source, {required MemoryRecord<Queue<E>> record, ...})` |
| `MemoryTissue.remember` / `rememberList` | Open and attach in one call so governed mutations persist automatically | Reads that never mutate | `MemoryTissue.remember<E, C extends Tissue<E>>(C source, {required MemoryRecord<E> record, ...})` |
| `MemoryTissueValue` | Persist a scalar `TissueValue` | Collections or maps | `MemoryTissueValue<V>(TissueValue<V> source, {required MemoryRecord<V> record, ...})` |
| `MemoryTissueMap` | Persist a keyed `TissueMap` without losing keys | Flat lists pretending to be maps | `MemoryTissueMap<K, V>(TissueMap<K, V> source, {required MemoryRecord<Map<K, V>> record, ...})` |
| (removed) `MemoryTissue.source` | The wrapper no longer exposes the tissue | Keep your own typed reference from construction | — |
| `MemoryTissue.close` | End the memory cell lifecycle | Disposing the tissue itself (the caller owns it) | `Future<void> close()` |

The code is the authority. When a signature above disagrees with the
installed package, the installed package wins and the deviation is
recorded.
